-- Krill Party RU — fresh database baseline.
-- Requires Supabase Auth and the supabase_realtime publication.
create extension if not exists pgcrypto;

create type public.room_visibility as enum ('public','private');
create type public.room_status as enum ('waiting','in_progress','finished');
create type public.player_role as enum ('host','player');
create type public.match_status as enum ('active','finished','cancelled');

create table public.profiles (
 id uuid primary key references auth.users(id) on delete cascade,
 username text unique check(username is null or username ~ '^[a-zA-Z0-9_]{3,24}$'),
 display_name text not null default 'Игрок' check(char_length(display_name) between 1 and 32),
 avatar_url text, created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table public.rooms (
 id uuid primary key default gen_random_uuid(), code text not null unique check(code ~ '^[A-Z0-9]{6}$'),
 name text not null check(char_length(name) between 2 and 48),
 host_id uuid not null references public.profiles(id), visibility public.room_visibility not null default 'public',
 status public.room_status not null default 'waiting', max_players smallint not null default 6 check(max_players between 2 and 8),
 turn_seconds smallint not null default 15 check(turn_seconds between 5 and 60),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table public.room_players (
 id uuid primary key default gen_random_uuid(), room_id uuid not null references public.rooms(id) on delete cascade,
 user_id uuid not null references public.profiles(id) on delete cascade, seat_index smallint not null check(seat_index between 1 and 8),
 role public.player_role not null default 'player', is_ready boolean not null default false,
 is_connected boolean not null default true, joined_at timestamptz not null default now(), last_seen_at timestamptz not null default now(),
 unique(room_id,user_id), unique(room_id,seat_index)
);
create table public.matches (
 id uuid primary key default gen_random_uuid(), room_id uuid not null references public.rooms(id) on delete cascade,
 match_number integer not null default 1 check(match_number>0), status public.match_status not null default 'active',
 current_turn_index smallint not null default 1, turn_seconds smallint not null check(turn_seconds between 5 and 60),
 turn_deadline timestamptz, turn_number integer not null default 1 check(turn_number>0),
 winner_id uuid references public.profiles(id) on delete set null,
 started_at timestamptz not null default now(), ended_at timestamptz, created_at timestamptz not null default now(),
 unique(room_id,match_number)
);
create unique index matches_one_active_per_room on public.matches(room_id) where status='active';
create table public.match_players (
 id uuid primary key default gen_random_uuid(), match_id uuid not null references public.matches(id) on delete cascade,
 user_id uuid not null references public.profiles(id) on delete cascade, seat_index smallint not null check(seat_index between 1 and 8),
 lives smallint not null default 3 check(lives between 0 and 3), score integer not null default 0 check(score>=0),
 eliminated_at timestamptz, unique(match_id,user_id), unique(match_id,seat_index)
);
create table public.answers (
 id uuid primary key default gen_random_uuid(), match_id uuid not null references public.matches(id) on delete cascade,
 match_player_id uuid not null references public.match_players(id) on delete cascade,
 turn_number integer not null check(turn_number>0), answer_text text not null check(char_length(answer_text) between 1 and 120),
 normalized_answer text not null, created_at timestamptz not null default now(),
 unique(match_id,normalized_answer), unique(match_id,turn_number)
);
create table public.game_events (
 id bigint generated always as identity primary key, room_id uuid not null references public.rooms(id) on delete cascade,
 match_id uuid references public.matches(id) on delete cascade, actor_id uuid references public.profiles(id) on delete set null,
 event_type text not null, payload jsonb not null default '{}'::jsonb, created_at timestamptz not null default now()
);
create index rooms_public_lobby_idx on public.rooms(status,created_at desc) where visibility='public';
create index room_players_user_idx on public.room_players(user_id,joined_at desc);
create index matches_room_idx on public.matches(room_id,created_at desc);
create index match_players_match_idx on public.match_players(match_id,seat_index);
create index answers_match_idx on public.answers(match_id,turn_number);
create index game_events_room_idx on public.game_events(room_id,created_at desc);

create function public.set_updated_at() returns trigger language plpgsql set search_path=public,pg_temp as $$ begin new.updated_at=now(); return new; end $$;
create trigger profiles_set_updated_at before update on public.profiles for each row execute function public.set_updated_at();
create trigger rooms_set_updated_at before update on public.rooms for each row execute function public.set_updated_at();
create function public.handle_new_user() returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
begin insert into public.profiles(id,display_name) values(new.id,left(coalesce(nullif(trim(new.raw_user_meta_data->>'display_name'),''),'Игрок'),32)) on conflict(id) do nothing; return new; end $$;
create trigger on_auth_user_created after insert on auth.users for each row execute function public.handle_new_user();

create function public.is_room_member(p_room_id uuid) returns boolean language sql stable security definer set search_path=public,pg_temp as $$
select exists(select 1 from public.room_players rp where rp.room_id=p_room_id and rp.user_id=auth.uid()) $$;
create function public.is_match_room_member(p_match_id uuid) returns boolean language sql stable security definer set search_path=public,pg_temp as $$
select exists(select 1 from public.matches m join public.room_players rp on rp.room_id=m.room_id where m.id=p_match_id and rp.user_id=auth.uid()) $$;

create function public._advance_turn(p_match_id uuid,p_actor uuid,p_event text,p_payload jsonb default '{}'::jsonb)
returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare m public.matches%rowtype; n smallint; alive integer; winner uuid;
begin
 select * into m from public.matches where id=p_match_id for update; if not found or m.status<>'active' then return; end if;
 select count(*) into alive from public.match_players where match_id=p_match_id and lives>0;
 if alive<=1 then
  select user_id into winner from public.match_players where match_id=p_match_id and lives>0 limit 1;
  update public.matches set status='finished',winner_id=winner,ended_at=now(),turn_deadline=null where id=p_match_id;
  update public.rooms set status='finished' where id=m.room_id;
  insert into public.game_events(room_id,match_id,actor_id,event_type,payload) values(m.room_id,p_match_id,p_actor,'match_finished',jsonb_build_object('winner_id',winner)); return;
 end if;
 select seat_index into n from public.match_players where match_id=p_match_id and lives>0 and seat_index>m.current_turn_index order by seat_index limit 1;
 if n is null then select min(seat_index) into n from public.match_players where match_id=p_match_id and lives>0; end if;
 update public.matches set current_turn_index=n,turn_number=turn_number+1,turn_deadline=now()+(turn_seconds*interval '1 second') where id=p_match_id;
 insert into public.game_events(room_id,match_id,actor_id,event_type,payload) values(m.room_id,p_match_id,p_actor,p_event,p_payload||jsonb_build_object('next_seat',n));
end $$;

create function public.create_room(p_name text,p_visibility public.room_visibility default 'public',p_max_players smallint default 6,p_turn_seconds smallint default 15)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare u uuid:=auth.uid(); r public.rooms%rowtype; c text; tries integer:=0;
begin
 if u is null then raise exception 'AUTH_REQUIRED'; end if;
 if p_max_players not between 2 and 8 then raise exception 'INVALID_MAX_PLAYERS'; end if;
 if p_turn_seconds not between 5 and 60 then raise exception 'INVALID_TURN_SECONDS'; end if;
 if char_length(trim(coalesce(p_name,''))) not between 2 and 48 then raise exception 'INVALID_ROOM_NAME'; end if;
 insert into public.profiles(id) values(u) on conflict(id) do nothing;
 loop c:=substr(upper(md5(random()::text||clock_timestamp()::text||u::text)),1,6); exit when not exists(select 1 from public.rooms where code=c); tries:=tries+1; if tries>10 then raise exception 'ROOM_CODE_GENERATION_FAILED'; end if; end loop;
 insert into public.rooms(code,name,host_id,visibility,max_players,turn_seconds) values(c,trim(p_name),u,p_visibility,p_max_players,p_turn_seconds) returning * into r;
 insert into public.room_players(room_id,user_id,seat_index,role,is_ready) values(r.id,u,1,'host',true);
 insert into public.game_events(room_id,actor_id,event_type,payload) values(r.id,u,'room_created',jsonb_build_object('visibility',p_visibility,'max_players',p_max_players));
 return jsonb_build_object('room_id',r.id,'code',r.code);
end $$;

create function public.join_room(p_code text) returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare u uuid:=auth.uid(); r public.rooms%rowtype; seat integer;
begin
 if u is null then raise exception 'AUTH_REQUIRED'; end if;
 select * into r from public.rooms where code=upper(trim(p_code)) for update; if not found then raise exception 'ROOM_NOT_FOUND'; end if;
 if r.status<>'waiting' then raise exception 'ROOM_NOT_JOINABLE'; end if;
 if exists(select 1 from public.room_players where room_id=r.id and user_id=u) then return jsonb_build_object('room_id',r.id,'code',r.code,'already_joined',true); end if;
 select coalesce(max(seat_index),0)+1 into seat from public.room_players where room_id=r.id;
 if seat>r.max_players then raise exception 'ROOM_FULL'; end if;
 insert into public.profiles(id) values(u) on conflict(id) do nothing;
 insert into public.room_players(room_id,user_id,seat_index) values(r.id,u,seat);
 insert into public.game_events(room_id,actor_id,event_type,payload) values(r.id,u,'player_joined',jsonb_build_object('seat_index',seat));
 return jsonb_build_object('room_id',r.id,'code',r.code,'seat_index',seat);
end $$;

create function public.set_ready(p_room_id uuid,p_ready boolean) returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare u uuid:=auth.uid(); begin if u is null then raise exception 'AUTH_REQUIRED'; end if;
 update public.room_players set is_ready=p_ready,last_seen_at=now() where room_id=p_room_id and user_id=u;
 if not found then raise exception 'NOT_ROOM_MEMBER'; end if;
 insert into public.game_events(room_id,actor_id,event_type,payload) values(p_room_id,u,'player_ready_changed',jsonb_build_object('ready',p_ready));
end $$;

create function public.start_match(p_room_id uuid) returns uuid language plpgsql security definer set search_path=public,pg_temp as $$
declare u uuid:=auth.uid(); r public.rooms%rowtype; n integer; mid uuid;
begin if u is null then raise exception 'AUTH_REQUIRED'; end if;
 select * into r from public.rooms where id=p_room_id for update; if not found then raise exception 'ROOM_NOT_FOUND'; end if;
 if r.host_id<>u then raise exception 'HOST_ONLY'; end if; if r.status<>'waiting' then raise exception 'ROOM_NOT_WAITING'; end if;
 select count(*) into n from public.room_players where room_id=p_room_id; if n<2 then raise exception 'NEED_TWO_PLAYERS'; end if;
 if exists(select 1 from public.room_players where room_id=p_room_id and not is_ready) then raise exception 'PLAYERS_NOT_READY'; end if;
 select coalesce(max(match_number),0)+1 into n from public.matches where room_id=p_room_id;
 insert into public.matches(room_id,match_number,status,current_turn_index,turn_seconds,turn_deadline) values(p_room_id,n,'active',1,r.turn_seconds,now()+(r.turn_seconds*interval '1 second')) returning id into mid;
 insert into public.match_players(match_id,user_id,seat_index) select mid,user_id,seat_index from public.room_players where room_id=p_room_id order by seat_index;
 update public.rooms set status='in_progress' where id=p_room_id;
 insert into public.game_events(room_id,match_id,actor_id,event_type,payload) values(p_room_id,mid,u,'match_started',jsonb_build_object('players',n));
 return mid;
end $$;

create function public.submit_answer(p_match_id uuid,p_answer text) returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare u uuid:=auth.uid(); m public.matches%rowtype; p public.match_players%rowtype; norm text;
begin if u is null then raise exception 'AUTH_REQUIRED'; end if;
 if char_length(trim(coalesce(p_answer,''))) not between 1 and 120 then raise exception 'INVALID_ANSWER'; end if;
 select * into m from public.matches where id=p_match_id for update; if not found or m.status<>'active' then raise exception 'MATCH_NOT_ACTIVE'; end if;
 if m.turn_deadline<=now() then raise exception 'TURN_EXPIRED'; end if;
 select * into p from public.match_players where match_id=p_match_id and user_id=u and lives>0;
 if not found then raise exception 'NOT_ACTIVE_PLAYER'; end if; if p.seat_index<>m.current_turn_index then raise exception 'NOT_YOUR_TURN'; end if;
 norm:=regexp_replace(lower(trim(p_answer)),'[[:space:][:punct:]]+','','g'); if norm='' then raise exception 'INVALID_ANSWER'; end if;
 insert into public.answers(match_id,match_player_id,turn_number,answer_text,normalized_answer) values(p_match_id,p.id,m.turn_number,trim(p_answer),norm);
 update public.match_players set score=score+1 where id=p.id;
 perform public._advance_turn(p_match_id,u,'answer_submitted',jsonb_build_object('answer',trim(p_answer),'seat_index',p.seat_index));
 return jsonb_build_object('accepted',true,'next_turn_number',m.turn_number+1);
exception when unique_violation then raise exception 'ANSWER_ALREADY_USED'; end $$;

create function public.resolve_timeout(p_match_id uuid) returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare m public.matches%rowtype; p public.match_players%rowtype; remaining smallint;
begin select * into m from public.matches where id=p_match_id for update; if not found or m.status<>'active' then raise exception 'MATCH_NOT_ACTIVE'; end if;
 if m.turn_deadline>now() then raise exception 'TURN_NOT_EXPIRED'; end if;
 select * into p from public.match_players where match_id=p_match_id and seat_index=m.current_turn_index and lives>0 for update;
 if not found then raise exception 'CURRENT_PLAYER_NOT_FOUND'; end if;
 update public.match_players set lives=lives-1,eliminated_at=case when lives=1 then now() else eliminated_at end where id=p.id returning lives into remaining;
 perform public._advance_turn(p_match_id,p.user_id,case when remaining=0 then 'player_eliminated' else 'player_lost_life' end,jsonb_build_object('user_id',p.user_id,'lives_left',remaining,'reason','timeout'));
 return jsonb_build_object('user_id',p.user_id,'lives_left',remaining); end $$;

create function public.leave_room(p_room_id uuid) returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare u uuid:=auth.uid(); r public.rooms%rowtype; begin if u is null then raise exception 'AUTH_REQUIRED'; end if;
 select * into r from public.rooms where id=p_room_id for update; if not found then return; end if;
 if r.status='in_progress' then update public.room_players set is_connected=false,last_seen_at=now() where room_id=p_room_id and user_id=u;
 else delete from public.room_players where room_id=p_room_id and user_id=u; if r.host_id=u then update public.rooms set status='finished' where id=p_room_id; end if; end if;
 insert into public.game_events(room_id,actor_id,event_type) values(p_room_id,u,'player_left'); end $$;

create function public.list_public_rooms() returns table(id uuid,code text,name text,host_id uuid,host_name text,player_count bigint,max_players smallint,turn_seconds smallint,created_at timestamptz)
language sql stable security definer set search_path=public,pg_temp as $$
select r.id,r.code,r.name,r.host_id,p.display_name,(select count(*) from public.room_players rp where rp.room_id=r.id),r.max_players,r.turn_seconds,r.created_at
from public.rooms r join public.profiles p on p.id=r.host_id where r.visibility='public' and r.status='waiting' order by r.created_at desc limit 100 $$;

alter table public.profiles enable row level security; alter table public.rooms enable row level security; alter table public.room_players enable row level security;
alter table public.matches enable row level security; alter table public.match_players enable row level security; alter table public.answers enable row level security; alter table public.game_events enable row level security;
create policy "profiles are public" on public.profiles for select to anon,authenticated using(true);
create policy "users update own profile" on public.profiles for update to authenticated using(id=(select auth.uid())) with check(id=(select auth.uid()));
create policy "anonymous users see public waiting rooms" on public.rooms for select to anon using(visibility='public' and status='waiting');
create policy "authenticated users see public rooms and their own rooms" on public.rooms for select to authenticated using((visibility='public' and status='waiting') or host_id=(select auth.uid()) or public.is_room_member(id));
create policy "room participants can view players" on public.room_players for select to authenticated using(public.is_room_member(room_id));
create policy "room participants can view matches" on public.matches for select to authenticated using(public.is_room_member(room_id));
create policy "room participants can view match players" on public.match_players for select to authenticated using(public.is_match_room_member(match_id));
create policy "room participants can view answers" on public.answers for select to authenticated using(public.is_match_room_member(match_id));
create policy "room participants can view events" on public.game_events for select to authenticated using(public.is_room_member(room_id));

revoke all on all tables in schema public from anon,authenticated;
grant select on public.profiles,public.rooms to anon,authenticated;
grant update(display_name,username,avatar_url) on public.profiles to authenticated;
grant select on public.room_players,public.matches,public.match_players,public.answers,public.game_events to authenticated;
revoke all on all functions in schema public from public,anon,authenticated;
grant execute on function public.create_room(text,public.room_visibility,smallint,smallint),public.join_room(text),public.set_ready(uuid,boolean),public.start_match(uuid),public.submit_answer(uuid,text),public.resolve_timeout(uuid),public.leave_room(uuid) to authenticated;
grant execute on function public.list_public_rooms() to anon,authenticated;
grant execute on function public.is_room_member(uuid),public.is_match_room_member(uuid) to authenticated;
revoke all on function public._advance_turn(uuid,uuid,text,jsonb) from public,anon,authenticated;

alter table public.profiles replica identity full; alter table public.rooms replica identity full; alter table public.room_players replica identity full;
alter table public.matches replica identity full; alter table public.match_players replica identity full; alter table public.answers replica identity full; alter table public.game_events replica identity full;
do $$ begin
 alter publication supabase_realtime add table public.rooms; alter publication supabase_realtime add table public.room_players;
 alter publication supabase_realtime add table public.matches; alter publication supabase_realtime add table public.match_players;
 alter publication supabase_realtime add table public.answers; alter publication supabase_realtime add table public.game_events;
exception when duplicate_object then null; end $$;


-- Defense-in-depth: only room participants may resolve expired turns or leave.
create or replace function public.resolve_timeout(p_match_id uuid)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare m public.matches%rowtype; p public.match_players%rowtype; remaining smallint;
begin
 if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
 select * into m from public.matches where id=p_match_id for update;
 if not found or m.status<>'active' then raise exception 'MATCH_NOT_ACTIVE'; end if;
 if not exists(select 1 from public.room_players rp where rp.room_id=m.room_id and rp.user_id=auth.uid()) then raise exception 'NOT_ROOM_MEMBER'; end if;
 if m.turn_deadline>now() then raise exception 'TURN_NOT_EXPIRED'; end if;
 select * into p from public.match_players where match_id=p_match_id and seat_index=m.current_turn_index and lives>0 for update;
 if not found then raise exception 'CURRENT_PLAYER_NOT_FOUND'; end if;
 update public.match_players set lives=lives-1,eliminated_at=case when lives=1 then now() else eliminated_at end where id=p.id returning lives into remaining;
 perform public._advance_turn(p_match_id,p.user_id,case when remaining=0 then 'player_eliminated' else 'player_lost_life' end,jsonb_build_object('user_id',p.user_id,'lives_left',remaining,'reason','timeout'));
 return jsonb_build_object('user_id',p.user_id,'lives_left',remaining);
end $$;
create or replace function public.leave_room(p_room_id uuid)
returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare u uuid:=auth.uid(); r public.rooms%rowtype;
begin
 if u is null then raise exception 'AUTH_REQUIRED'; end if;
 select * into r from public.rooms where id=p_room_id for update;
 if not found then raise exception 'ROOM_NOT_FOUND'; end if;
 if not exists(select 1 from public.room_players where room_id=p_room_id and user_id=u) then raise exception 'NOT_ROOM_MEMBER'; end if;
 if r.status='in_progress' then update public.room_players set is_connected=false,last_seen_at=now() where room_id=p_room_id and user_id=u;
 else delete from public.room_players where room_id=p_room_id and user_id=u; if r.host_id=u then update public.rooms set status='finished' where id=p_room_id; end if; end if;
 insert into public.game_events(room_id,actor_id,event_type) values(p_room_id,u,'player_left');
end $$;


-- Keep RLS helper functions outside the exposed PostgREST schema.
create schema if not exists private;
revoke all on schema private from public,anon;
grant usage on schema private to authenticated;
create or replace function private.is_room_member(p_room_id uuid)
returns boolean language sql stable security definer set search_path=public,pg_temp as $$
 select exists(select 1 from public.room_players rp where rp.room_id=p_room_id and rp.user_id=auth.uid())
$$;
create or replace function private.is_match_room_member(p_match_id uuid)
returns boolean language sql stable security definer set search_path=public,pg_temp as $$
 select exists(select 1 from public.matches m join public.room_players rp on rp.room_id=m.room_id where m.id=p_match_id and rp.user_id=auth.uid())
$$;
grant execute on function private.is_room_member(uuid),private.is_match_room_member(uuid) to authenticated;
drop policy if exists "authenticated users see public rooms and their own rooms" on public.rooms;
create policy "authenticated users see public rooms and their own rooms" on public.rooms for select to authenticated using((visibility='public' and status='waiting') or host_id=(select auth.uid()) or private.is_room_member(id));
drop policy if exists "room participants can view players" on public.room_players;
create policy "room participants can view players" on public.room_players for select to authenticated using(private.is_room_member(room_id));
drop policy if exists "room participants can view matches" on public.matches;
create policy "room participants can view matches" on public.matches for select to authenticated using(private.is_room_member(room_id));
drop policy if exists "room participants can view match players" on public.match_players;
create policy "room participants can view match players" on public.match_players for select to authenticated using(private.is_match_room_member(match_id));
drop policy if exists "room participants can view answers" on public.answers;
create policy "room participants can view answers" on public.answers for select to authenticated using(private.is_match_room_member(match_id));
drop policy if exists "room participants can view events" on public.game_events;
create policy "room participants can view events" on public.game_events for select to authenticated using(private.is_room_member(room_id));
revoke all on function public.is_room_member(uuid),public.is_match_room_member(uuid) from public,anon,authenticated;
create or replace function public.list_public_rooms()
returns table(id uuid,code text,name text,host_id uuid,host_name text,player_count bigint,max_players smallint,turn_seconds smallint,created_at timestamptz)
language sql stable security definer set search_path=public,pg_temp as $
 select r.id,r.code,r.name,r.host_id,p.display_name,(select count(*) from public.room_players rp where rp.room_id=r.id),r.max_players,r.turn_seconds,r.created_at
 from public.rooms r join public.profiles p on p.id=r.host_id where r.visibility='public' and r.status='waiting' order by r.created_at desc limit 100
$$;
revoke all on function public.list_public_rooms() from public;
grant execute on function public.list_public_rooms() to anon,authenticated;


-- Remove leftover Wishwell Storage policies. Krill uploads are private until dedicated flows exist.
drop policy if exists "public reads need cover images" on storage.objects;
drop policy if exists "users delete own need cover images" on storage.objects;
drop policy if exists "users update own need cover images" on storage.objects;
drop policy if exists "users upload own need cover images" on storage.objects;


-- Round prompts make every match playable from the first turn.
create table public.game_topics (
 id text primary key,
 prompt text not null unique check(char_length(prompt) between 5 and 120),
 category text not null,
 is_active boolean not null default true,
 created_at timestamptz not null default now()
);
insert into public.game_topics(id,prompt,category) values
('europe-cities','Назови город Европы','География'),
('world-capitals','Назови столицу любой страны','География'),
('belarus-cities','Назови город Беларуси','Беларусь'),
('asian-countries','Назови страну Азии','География'),
('african-countries','Назови страну Африки','География'),
('rivers','Назови известную реку','География'),
('islands','Назови остров','География'),
('mountains','Назови гору или горный массив','География'),
('water-animals','Назови животное, которое живёт в воде','Животные'),
('wild-animals','Назови дикое животное','Животные'),
('plants','Назови растение или дерево','Природа'),
('sports','Назови вид спорта','Спорт'),
('footballers','Назови известного футболиста','Спорт'),
('dota-heroes','Назови героя Dota 2','Игры'),
('cs-maps','Назови карту Counter-Strike','Игры'),
('video-games','Назови компьютерную или консольную игру','Игры'),
('minecraft-items','Назови предмет из Minecraft','Игры'),
('anime-characters','Назови персонажа аниме','Культура'),
('horror-movies','Назови фильм ужасов','Кино'),
('actors','Назови актёра или актрису','Кино'),
('rappers','Назови рэп-исполнителя','Музыка'),
('music-groups','Назови музыкальную группу','Музыка'),
('albums','Назови музыкальный альбом','Музыка'),
('car-brands','Назови марку автомобиля','Технологии'),
('it-companies','Назови IT-компанию','Технологии'),
('programming-languages','Назови язык программирования','Технологии'),
('social-networks','Назови социальную сеть','Технологии'),
('food','Назови блюдо или продукт питания','Еда'),
('belarus-food','Назови белорусское блюдо','Беларусь'),
('professions','Назови профессию','Общество'),
('currencies','Назови валюту','Экономика'),
('school-subjects','Назови школьный предмет','Образование')
on conflict(id) do nothing;
alter table public.matches add column topic_id text references public.game_topics(id);
update public.matches set topic_id=(select id from public.game_topics where is_active order by id limit 1) where topic_id is null;
alter table public.matches alter column topic_id set not null;
alter table public.game_topics enable row level security;
create policy "active topics are readable" on public.game_topics for select to authenticated using(is_active);
grant select on public.game_topics to authenticated;

create or replace function public.start_match(p_room_id uuid) returns uuid
language plpgsql security definer set search_path=public,pg_temp as $$
declare v_user uuid:=auth.uid(); v_room public.rooms%rowtype; v_count integer; v_match uuid; v_num integer; v_topic text;
begin
 if v_user is null then raise exception 'AUTH_REQUIRED'; end if;
 select * into v_room from public.rooms where id=p_room_id for update;
 if not found then raise exception 'ROOM_NOT_FOUND'; end if;
 if v_room.host_id<>v_user then raise exception 'HOST_ONLY'; end if;
 if v_room.status<>'waiting' then raise exception 'ROOM_NOT_WAITING'; end if;
 select count(*) into v_count from public.room_players where room_id=p_room_id;
 if v_count<2 then raise exception 'NEED_TWO_PLAYERS'; end if;
 if exists(select 1 from public.room_players where room_id=p_room_id and not is_ready) then raise exception 'PLAYERS_NOT_READY'; end if;
 select id into v_topic from public.game_topics where is_active order by random() limit 1;
 if v_topic is null then raise exception 'NO_ACTIVE_TOPICS'; end if;
 select coalesce(max(match_number),0)+1 into v_num from public.matches where room_id=p_room_id;
 insert into public.matches(room_id,match_number,topic_id,status,current_turn_index,turn_seconds,turn_deadline)
 values(p_room_id,v_num,v_topic,'active',1,v_room.turn_seconds,now()+(v_room.turn_seconds*interval '1 second'))
 returning id into v_match;
 insert into public.match_players(match_id,user_id,seat_index)
 select v_match,user_id,seat_index from public.room_players where room_id=p_room_id order by seat_index;
 update public.rooms set status='in_progress' where id=p_room_id;
 insert into public.game_events(room_id,match_id,actor_id,event_type,payload)
 values(p_room_id,v_match,v_user,'match_started',jsonb_build_object('players',v_count,'topic_id',v_topic));
 return v_match;
end $$;
