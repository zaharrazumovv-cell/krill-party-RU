-- Cover foreign keys used by joins, cleanup and leaderboard queries.
create index if not exists answers_match_player_idx on public.answers(match_player_id);
create index if not exists game_events_actor_idx on public.game_events(actor_id);
create index if not exists game_events_match_idx on public.game_events(match_id);
create index if not exists match_players_user_idx on public.match_players(user_id);
create index if not exists matches_topic_idx on public.matches(topic_id);
create index if not exists matches_winner_idx on public.matches(winner_id);
create index if not exists rooms_host_idx on public.rooms(host_id);
