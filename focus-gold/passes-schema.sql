create table public.focus_gold_attempts (
 id uuid primary key default gen_random_uuid(),
 game_id text not null references public.focus_gold_programs(id),
 player_name text not null check(char_length(player_name) between 1 and 20),
 token_hash text not null, ip_hash text not null,
 answers jsonb not null, min_duration_ms integer not null,
 started_at timestamptz not null default now(),
 finalized_at timestamptz, passed boolean, response_ms integer
);
create index focus_gold_attempts_rate on public.focus_gold_attempts(ip_hash,started_at);
alter table public.focus_gold_attempts enable row level security;
revoke all on public.focus_gold_attempts from anon,authenticated;
grant all on public.focus_gold_attempts to service_role;
create table public.focus_gold_passes (
 attempt_id uuid primary key references public.focus_gold_attempts(id),
 game_id text not null references public.focus_gold_programs(id),
 player_name text not null check(char_length(player_name) between 1 and 20),
 passed_at timestamptz not null, response_ms integer not null
);
create index focus_gold_passes_program_date on public.focus_gold_passes(game_id,passed_at desc,attempt_id);
alter table public.focus_gold_passes enable row level security;
revoke all on public.focus_gold_passes from anon,authenticated;
grant select on public.focus_gold_passes to anon,authenticated;
grant all on public.focus_gold_passes to service_role;
create policy "focus_gold_public_pass_list" on public.focus_gold_passes for select to anon,authenticated using(true);
comment on table public.focus_gold_passes is 'Public mission pass list: participant-provided display name, program, completion time. Writes only through token-authenticated Edge Function.';
