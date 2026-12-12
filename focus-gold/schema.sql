create table public.focus_gold_programs (
 id text primary key, title text not null, difficulty text not null check (difficulty in ('easy','hard')), config jsonb not null
);
alter table public.focus_gold_programs enable row level security;
grant select on public.focus_gold_programs to anon, authenticated;
create policy "focus_gold_catalog_read" on public.focus_gold_programs for select to anon, authenticated using (true);
create table public.focus_gold_results (
 id uuid primary key, user_id uuid not null references auth.users(id) on delete cascade,
 game_id text not null references public.focus_gold_programs(id),
 correct boolean not null, response_ms integer not null check(response_ms between 0 and 86400000),
 created_at timestamptz not null default now()
);
create index focus_gold_results_owner_date on public.focus_gold_results(user_id,created_at desc);
alter table public.focus_gold_results enable row level security;
grant select, insert on public.focus_gold_results to authenticated;
revoke all on public.focus_gold_results from anon;
create policy "focus_gold_results_read_own" on public.focus_gold_results for select to authenticated using ((select auth.uid())=user_id);
create policy "focus_gold_results_insert_own" on public.focus_gold_results for insert to authenticated with check ((select auth.uid())=user_id);
comment on table public.focus_gold_results is 'FOCUS GOLD private game results. RLS restricts each user to their own records.';
