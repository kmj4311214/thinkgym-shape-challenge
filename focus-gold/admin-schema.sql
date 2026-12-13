-- Administrator membership is server-managed; users cannot grant themselves access.
create table public.focus_gold_admins(user_id uuid primary key references auth.users(id) on delete cascade,granted_at timestamptz not null default now());
alter table public.focus_gold_admins enable row level security;
revoke all on public.focus_gold_admins from anon,authenticated;
grant all on public.focus_gold_admins to service_role;

create view public.focus_gold_admin_players with(security_invoker=true) as
with identities as (
 select 'account:'||user_id::text as player_key,display_name as name,phone,created_at as joined_at,true as member from public.focus_gold_accounts where user_id is not null
 union all
 select k,(array_agg(name order by at desc))[1],null::text,min(at),false from (
  select public.focus_gold_name_key(player_name) k,player_name name,started_at at from public.focus_gold_attempts where player_key is null
  union all select player_key,display_name,awarded_at from public.focus_gold_point_events where player_key not like 'account:%'
 ) old group by k
), activity as (
 select coalesce(player_key,public.focus_gold_name_key(player_name)) k,count(*) as starts,count(finalized_at) as finishes,
 count(*) filter(where passed) as passes,count(distinct game_id) filter(where passed) as programs,
 count(distinct (finalized_at at time zone 'Asia/Seoul')::date) as days,max(coalesce(finalized_at,started_at)) as last_seen
 from public.focus_gold_attempts group by 1
), points as (select player_key,sum(points) as total from public.focus_gold_point_events group by 1),
badges as (select player_key,count(*) as badges from public.focus_gold_badge_awards group by 1),
merged as (
 select i.*,coalesce(a.starts,0) as starts,coalesce(a.finishes,0) as finishes,coalesce(a.passes,0) as passes,
 coalesce(a.programs,0) as programs,coalesce(a.days,0) as days,a.last_seen,coalesce(p.total,0) as points,coalesce(b.badges,0) as badges
 from identities i left join activity a on a.k=i.player_key left join points p using(player_key) left join badges b using(player_key)
)
select *,case when points>0 then dense_rank() over(order by points desc) end as rank from merged;
revoke all on public.focus_gold_admin_players from anon,authenticated;
grant select on public.focus_gold_admin_players to service_role;

create function public.focus_gold_admin_snapshot(p_search text default '',p_days integer default 0,p_offset integer default 0,p_sort text default 'points',p_game text default null) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare result jsonb; people jsonb; filtered_count bigint; summary jsonb; board jsonb;
 today date:=(now() at time zone 'Asia/Seoul')::date; week date:=date_trunc('week',now() at time zone 'Asia/Seoul')::date;
 since_at timestamptz:=case when p_days in(7,30) then ((now() at time zone 'Asia/Seoul')::date-(p_days-1))::timestamp at time zone 'Asia/Seoul' else '-infinity'::timestamptz end;
begin
 perform public.focus_gold_settle_weeks();
 select jsonb_build_object('members',(select count(*) from public.focus_gold_accounts where user_id is not null),
 'participants',(select count(*) from public.focus_gold_admin_players),
 'todayPlayers',(select count(distinct coalesce(player_key,public.focus_gold_name_key(player_name))) from public.focus_gold_attempts where (finalized_at at time zone 'Asia/Seoul')::date=today),
 'finishes',(select count(*) from public.focus_gold_attempts where finalized_at>=since_at),
 'passes',(select count(*) from public.focus_gold_attempts where finalized_at>=since_at and passed),
 'points',(select coalesce(sum(points),0) from public.focus_gold_point_events),
 'badges',(select count(*) from public.focus_gold_badge_awards)) into summary;
 with period_activity as (
 select coalesce(player_key,public.focus_gold_name_key(player_name)) k,count(*) as period_starts,count(finalized_at) as period_finishes,count(*) filter(where passed) as period_passes
 from public.focus_gold_attempts where coalesce(finalized_at,started_at)>=since_at group by 1
 ), filtered as (
 select v.*,coalesce(a.period_starts,0) as period_starts,coalesce(a.period_finishes,0) as period_finishes,coalesce(a.period_passes,0) as period_passes
 from public.focus_gold_admin_players v left join period_activity a on a.k=v.player_key
 where (p_search='' or position(lower(p_search) in lower(v.name))>0 or position(p_search in coalesce(v.phone,''))>0)
 and (p_days=0 or a.period_starts>0)
 ), counted as (select count(*) as total from filtered), paged as (
 select f.* from filtered f order by
 case when p_sort='badges' then badges end desc,
 case when p_sort='plays' then period_finishes end desc,
 case when p_sort='recent' then last_seen end desc nulls last,points desc,player_key
 limit 25 offset greatest(0,least(p_offset,1000000))
 )
 select (select total from counted),coalesce(jsonb_agg((to_jsonb(paged)-'phone')||jsonb_build_object('phone',case when phone is null then null else left(phone,3)||'-****-'||right(phone,4) end)),'[]'::jsonb) into filtered_count,people from paged;
 with ranked as (
 select d.player_key,(array_agg(d.display_name order by d.first_pass_at desc))[1] as name,count(*) as days,max(d.first_pass_at) as reached,
 row_number() over(order by count(*) desc,max(d.first_pass_at),d.player_key) as place
 from public.focus_gold_program_days d where d.game_id=p_game and play_day>=week and play_day<week+7 group by d.player_key
 ) select coalesce(jsonb_agg(jsonb_build_object('name',name,'days',days,'rank',place,'reward',case place when 1 then 10 when 2 then 6 when 3 then 3 else 0 end) order by place),'[]'::jsonb) into board from (select * from ranked order by place limit 100) x;
 return jsonb_build_object('summary',summary,'people',people,'total',filtered_count,'offset',p_offset,'weeklyBoard',board,'weekStart',week,'weekEnd',week+6,'updatedAt',now());
end;$$;

create function public.focus_gold_admin_detail(p_player text,p_offset integer default 0) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare person jsonb; badges jsonb; history jsonb; events jsonb; programs jsonb;
begin
 select to_jsonb(v) into person from public.focus_gold_admin_players v where player_key=p_player;
 if person is null then return null;end if;
 badges:=public.focus_gold_badges(p_player);
 select coalesce(jsonb_agg(to_jsonb(h) order by h.started_at desc),'[]'::jsonb) into history from (
 select a.game_id,g.title,a.started_at,a.finalized_at,a.passed from public.focus_gold_attempts a join public.focus_gold_programs g on g.id=a.game_id
 where coalesce(a.player_key,public.focus_gold_name_key(a.player_name))=p_player order by a.started_at desc,a.id limit 25 offset greatest(0,least(p_offset,1000000))
 ) h;
 select coalesce(jsonb_agg(to_jsonb(e) order by e.awarded_at desc),'[]'::jsonb) into events from (
 select kind,points,point_day,game_id,place,week_start,awarded_at from public.focus_gold_point_events where player_key=p_player order by awarded_at desc,id limit 25 offset greatest(0,least(p_offset,1000000))
 ) e;
 select coalesce(jsonb_agg(to_jsonb(p) order by id),'[]'::jsonb) into programs from (
 select g.id,g.title,g.difficulty,count(a.id) as starts,count(a.finalized_at) as finishes,count(a.id) filter(where a.passed) as passes,max(a.finalized_at) as last_finished
 from public.focus_gold_programs g left join public.focus_gold_attempts a on a.game_id=g.id and coalesce(a.player_key,public.focus_gold_name_key(a.player_name))=p_player group by g.id
 ) p;
 return jsonb_build_object('person',person,'badges',badges,'history',history,'events',events,'programs',programs,'eventCount',(select count(*) from public.focus_gold_point_events where player_key=p_player),'offset',p_offset);
end;$$;
revoke all on function public.focus_gold_admin_snapshot(text,integer,integer,text,text),public.focus_gold_admin_detail(text,integer) from public,anon,authenticated;
grant execute on function public.focus_gold_admin_snapshot(text,integer,integer,text,text),public.focus_gold_admin_detail(text,integer) to service_role;
