-- All scoring writes are performed atomically by service-role-only invoker functions.
create table public.focus_gold_point_settings(singleton boolean primary key default true check(singleton), launched_at timestamptz not null default now());
insert into public.focus_gold_point_settings(singleton) values(true);
create table public.focus_gold_point_events(
 id uuid primary key default gen_random_uuid(), player_key text not null, display_name text not null,
 kind text not null check(kind in ('daily','podium')), points integer not null check(points>0),
 point_day date not null, game_id text references public.focus_gold_programs(id), week_start date,
 place integer check(place between 1 and 3), attempt_id uuid references public.focus_gold_attempts(id),
 awarded_at timestamptz not null default now(),
 check((kind='daily' and points=1 and week_start is null and place is null) or (kind='podium' and week_start is not null and game_id is not null and points=case place when 1 then 10 when 2 then 6 when 3 then 3 else 0 end))
);
create unique index focus_gold_daily_once on public.focus_gold_point_events(player_key,point_day) where kind='daily';
create unique index focus_gold_podium_once on public.focus_gold_point_events(player_key,game_id,week_start) where kind='podium';
create index focus_gold_points_player on public.focus_gold_point_events(player_key,awarded_at desc);
create table public.focus_gold_program_days(
 player_key text not null, game_id text not null references public.focus_gold_programs(id), play_day date not null,
 display_name text not null, first_pass_at timestamptz not null,
 primary key(player_key,game_id,play_day)
);
create index focus_gold_program_days_week on public.focus_gold_program_days(play_day,game_id);
create table public.focus_gold_week_settlements(week_start date not null,game_id text not null references public.focus_gold_programs(id),settled_at timestamptz not null default now(),primary key(week_start,game_id));
alter table public.focus_gold_point_settings enable row level security;
alter table public.focus_gold_point_events enable row level security;
alter table public.focus_gold_program_days enable row level security;
alter table public.focus_gold_week_settlements enable row level security;
revoke all on public.focus_gold_point_settings,public.focus_gold_point_events,public.focus_gold_program_days,public.focus_gold_week_settlements from anon,authenticated;
grant all on public.focus_gold_point_settings,public.focus_gold_point_events,public.focus_gold_program_days,public.focus_gold_week_settlements to service_role;

create function public.focus_gold_name_key(p_name text) returns text language sql immutable strict security invoker set search_path='' as $$
 select lower(regexp_replace(normalize(btrim(p_name),NFC),'\s+','','g'));
$$;
revoke all on function public.focus_gold_name_key(text) from public,anon,authenticated;
grant execute on function public.focus_gold_name_key(text) to service_role;

create function public.focus_gold_settle_weeks() returns void language plpgsql security invoker set search_path='' as $$
declare current_week date:=date_trunc('week',now() at time zone 'Asia/Seoul')::date; item record; claimed integer;
begin
 perform pg_advisory_xact_lock(67329410);
 for item in select distinct date_trunc('week',d.play_day::timestamp)::date as week_start,d.game_id
 from public.focus_gold_program_days d where d.play_day<current_week
 and not exists(select 1 from public.focus_gold_week_settlements s where s.week_start=date_trunc('week',d.play_day::timestamp)::date and s.game_id=d.game_id)
 loop
  insert into public.focus_gold_week_settlements(week_start,game_id) values(item.week_start,item.game_id) on conflict do nothing;
  get diagnostics claimed=row_count;
  if claimed=1 then
   insert into public.focus_gold_point_events(player_key,display_name,kind,points,point_day,game_id,week_start,place)
   select ranked.player_key,ranked.display_name,'podium',case ranked.place when 1 then 10 when 2 then 6 else 3 end,current_week,item.game_id,item.week_start,ranked.place::integer
   from (select d.player_key,(array_agg(d.display_name order by d.first_pass_at desc))[1] as display_name,
   row_number() over(order by count(*) desc,max(d.first_pass_at) asc,d.player_key asc) as place
   from public.focus_gold_program_days d where d.game_id=item.game_id and d.play_day>=item.week_start and d.play_day<item.week_start+7 group by d.player_key) ranked
   where ranked.place<=3 on conflict do nothing;
  end if;
 end loop;
end;$$;
revoke all on function public.focus_gold_settle_weeks() from public,anon,authenticated;
grant execute on function public.focus_gold_settle_weeks() to service_role;

create function public.focus_gold_finish(p_id uuid,p_token_hash text,p_selected jsonb) returns jsonb language plpgsql security invoker set search_path='' as $$
declare a public.focus_gold_attempts%rowtype; conf jsonb; chosen integer[]; expected integer[]; wanted integer;
 elapsed integer; player text; day_key date; daily_added integer:=0; daily_done boolean:=false; eligible boolean;
begin
 select * into a from public.focus_gold_attempts where id=p_id and token_hash=p_token_hash for update;
 if not found then raise exception 'Invalid attempt token' using errcode='28000';end if;
 if jsonb_typeof(p_selected)<>'array' then raise exception 'Invalid answer';end if;
 select config into conf from public.focus_gold_programs where id=a.game_id;
 wanted:=case when conf->>'targets'='2' then 2 else 1 end;
 if jsonb_array_length(p_selected)<>wanted then raise exception 'Invalid answer count';end if;
 select array_agg(v::integer order by v::integer) into chosen from jsonb_array_elements_text(p_selected) v;
 if exists(select 1 from unnest(chosen) v where v<0 or v>case when conf->>'mode'='count' then 100 else (conf->>'cups')::integer-1 end)
 or (select count(distinct v) from unnest(chosen) v)<>wanted then raise exception 'Invalid answer values';end if;
 if a.finalized_at is null then
  elapsed:=floor(extract(epoch from now()-a.started_at)*1000)::integer;
  if elapsed<a.min_duration_ms then raise exception 'Test not finished';end if;
  if elapsed>86400000 then raise exception 'Attempt expired';end if;
  select array_agg(v::integer order by v::integer) into expected from jsonb_array_elements_text(a.answers) v;
  update public.focus_gold_attempts set passed=(chosen=expected),finalized_at=now(),response_ms=greatest(0,elapsed-a.min_duration_ms) where id=a.id returning * into a;
 end if;
 if a.passed then
  insert into public.focus_gold_passes(attempt_id,game_id,player_name,passed_at,response_ms)
  values(a.id,a.game_id,a.player_name,a.finalized_at,a.response_ms) on conflict do nothing;
 end if;
 select a.started_at>=s.launched_at into eligible from public.focus_gold_point_settings s where singleton;
 player:=public.focus_gold_name_key(a.player_name);day_key:=(a.finalized_at at time zone 'Asia/Seoul')::date;
 if eligible then
  insert into public.focus_gold_point_events(player_key,display_name,kind,points,point_day,game_id,attempt_id)
  values(player,a.player_name,'daily',1,day_key,a.game_id,a.id) on conflict do nothing;
  get diagnostics daily_added=row_count;
  daily_done:=true;
  if a.passed then
   insert into public.focus_gold_program_days(player_key,game_id,play_day,display_name,first_pass_at)
   values(player,a.game_id,day_key,a.player_name,a.finalized_at) on conflict do nothing;
  end if;
 end if;
 perform public.focus_gold_settle_weeks();
 return jsonb_build_object('correct',a.passed,'answers',a.answers,'passSaved',a.passed,'dailyAdded',daily_added=1,'dailyAwarded',daily_done,'pointsTotal',(select coalesce(sum(points),0) from public.focus_gold_point_events where player_key=player));
end;$$;
revoke all on function public.focus_gold_finish(uuid,text,jsonb) from public,anon,authenticated;
grant execute on function public.focus_gold_finish(uuid,text,jsonb) to service_role;

create function public.focus_gold_points_snapshot(p_name text,p_game text) returns jsonb language plpgsql security invoker set search_path='' as $$
declare today date:=(now() at time zone 'Asia/Seoul')::date; week date:=date_trunc('week',now() at time zone 'Asia/Seoul')::date;
 player text:=public.focus_gold_name_key(coalesce(p_name,'')); streak integer:=0; cursor_day date; data jsonb; board jsonb; overall jsonb; events jsonb; my_rank bigint; my_days bigint; my_game_today boolean;
begin
 perform public.focus_gold_settle_weeks();
 cursor_day:=today;
 if not exists(select 1 from public.focus_gold_point_events where player_key=player and kind='daily' and point_day=cursor_day) then cursor_day:=today-1;end if;
 while exists(select 1 from public.focus_gold_point_events where player_key=player and kind='daily' and point_day=cursor_day) loop streak:=streak+1;cursor_day:=cursor_day-1;end loop;
 select jsonb_build_object('name',p_name,'total',coalesce(sum(points),0),'todayEarned',coalesce(bool_or(kind='daily' and point_day=today),false),'playDays',count(*) filter(where kind='daily'),'streak',streak) into data from public.focus_gold_point_events where player_key=player;
 with ranked as (select player_key,(array_agg(display_name order by first_pass_at desc))[1] as name,count(*) as days,
 row_number() over(order by count(*) desc,max(first_pass_at) asc,player_key asc) as place
 from public.focus_gold_program_days where game_id=p_game and play_day>=week and play_day<week+7 group by player_key)
 select coalesce(jsonb_agg(jsonb_build_object('name',name,'days',days,'rank',place,'reward',case place when 1 then 10 when 2 then 6 when 3 then 3 else 0 end) order by place) filter(where place<=20),'[]'::jsonb),max(place) filter(where player_key=player),max(days) filter(where player_key=player) into board,my_rank,my_days from ranked;
 select exists(select 1 from public.focus_gold_program_days where game_id=p_game and player_key=player and play_day=today) into my_game_today;
 select coalesce(jsonb_agg(to_jsonb(b) order by b.total desc,b.name),'[]'::jsonb) into overall from
 (select (array_agg(display_name order by awarded_at desc,id))[1] as name,sum(points) as total from public.focus_gold_point_events group by player_key order by sum(points) desc,player_key limit 50) b;
 select coalesce(jsonb_agg(to_jsonb(e) order by e.awarded_at desc),'[]'::jsonb) into events from
 (select kind,points,point_day,game_id,week_start,place,awarded_at from public.focus_gold_point_events where player_key=player order by awarded_at desc limit 20) e;
 return jsonb_build_object('today',today,'weekStart',week,'weekEnd',week+6,'participant',data,'weeklyBoard',board,'overallBoard',overall,'events',events,'myRank',my_rank,'myDays',coalesce(my_days,0),'gameToday',my_game_today);
end;$$;
revoke all on function public.focus_gold_points_snapshot(text,text) from public,anon,authenticated;
grant execute on function public.focus_gold_points_snapshot(text,text) to service_role;
