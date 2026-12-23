-- Server-side timeout resolution and reconnect support.
create extension if not exists pg_cron with schema pg_catalog;

create or replace function private.process_due_turns()
returns integer
language plpgsql
security definer
set search_path = public, private, pg_temp
as $$
declare
  v_match public.matches%rowtype;
  v_player public.match_players%rowtype;
  v_remaining smallint;
  v_processed integer := 0;
begin
  for v_match in
    select *
    from public.matches
    where status = 'active'
      and turn_deadline is not null
      and turn_deadline <= now()
    order by turn_deadline
    for update skip locked
    limit 50
  loop
    select *
      into v_player
    from public.match_players
    where match_id = v_match.id
      and seat_index = v_match.current_turn_index
      and lives > 0
    for update;

    if not found then continue; end if;

    update public.match_players
       set lives = lives - 1,
           eliminated_at = case when lives = 1 then now() else eliminated_at end
     where id = v_player.id
     returning lives into v_remaining;

    perform public._advance_turn(
      v_match.id,
      v_player.user_id,
      case when v_remaining = 0 then 'player_eliminated' else 'player_lost_life' end,
      jsonb_build_object('user_id',v_player.user_id,'lives_left',v_remaining,'reason','timeout')
    );
    v_processed := v_processed + 1;
  end loop;
  return v_processed;
end;
$$;

revoke all on function private.process_due_turns() from public, anon, authenticated;

create or replace function public.reconnect_room(p_room_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_user uuid := auth.uid();
  v_room public.rooms%rowtype;
begin
  if v_user is null then raise exception 'AUTH_REQUIRED'; end if;
  select * into v_room from public.rooms where id = p_room_id;
  if not found then raise exception 'ROOM_NOT_FOUND'; end if;

  update public.room_players
     set is_connected = true, last_seen_at = now()
   where room_id = p_room_id and user_id = v_user and is_connected = false;

  if not exists (select 1 from public.room_players where room_id=p_room_id and user_id=v_user) then
    raise exception 'NOT_ROOM_MEMBER';
  end if;

  return jsonb_build_object('room_id',v_room.id,'status',v_room.status,'code',v_room.code);
end;
$$;

revoke all on function public.reconnect_room(uuid) from public, anon, authenticated;
grant execute on function public.reconnect_room(uuid) to authenticated;

do $$
begin
  if not exists (select 1 from cron.job where jobname='krill-party-timeouts') then
    perform cron.schedule('krill-party-timeouts','2 seconds','select private.process_due_turns();');
  else
    perform cron.alter_job(
      job_id := (select jobid from cron.job where jobname='krill-party-timeouts' limit 1),
      schedule := '2 seconds',
      command := 'select private.process_due_turns();',
      active := true
    );
  end if;
end;
$$;

-- Retain only seven days of scheduler execution history.
do $do$
begin
  if not exists (select 1 from cron.job where jobname='krill-party-cron-cleanup') then
    perform cron.schedule(
      'krill-party-cron-cleanup',
      '0 0 * * *',
      'delete from cron.job_run_details where end_time < now() - interval ''7 days'''
    );
  end if;
end;
$do$;
