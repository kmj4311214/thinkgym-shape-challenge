create table public.focus_gold_admin_logins(auth_email text not null unique,login_id text primary key check(login_id ~ '^[a-z0-9_]{3,30}$'),user_id uuid not null unique references auth.users(id) on delete cascade);
alter table public.focus_gold_admin_logins enable row level security;
revoke all on public.focus_gold_admin_logins from anon,authenticated;
grant all on public.focus_gold_admin_logins to service_role;
