-- Verified activity only; awards survive later inactivity and month changes.
create table public.focus_gold_badge_awards(
 player_key text not null, badge_id text not null, period_key text not null default 'lifetime',
 earned_at timestamptz not null default now(), primary key(player_key,badge_id,period_key)
);
alter table public.focus_gold_badge_awards enable row level security;
revoke all on public.focus_gold_badge_awards from anon,authenticated;
grant all on public.focus_gold_badge_awards to service_role;
create index focus_gold_attempts_player_badges on public.focus_gold_attempts(public.focus_gold_name_key(player_name),finalized_at) where finalized_at is not null;

create function public.focus_gold_badges(p_name text) returns jsonb language plpgsql security invoker set search_path='' as $$
declare k text:=public.focus_gold_name_key(p_name); m jsonb; defs jsonb; fresh jsonb; awards jsonb;
 month_key text:=to_char(now() at time zone 'Asia/Seoul','YYYY-MM');
begin
 perform pg_advisory_xact_lock(hashtextextended('focus-gold-badges:'||k,0));
 with activity as (
  select a.*,g.difficulty,(a.finalized_at at time zone 'Asia/Seoul')::date as day
  from public.focus_gold_attempts a join public.focus_gold_programs g on g.id=a.game_id
  where public.focus_gold_name_key(a.player_name)=k and k<>'' and a.finalized_at is not null
  and a.started_at >= (select launched_at from public.focus_gold_point_settings where singleton)
 ), stats as (
  select count(*) as finishes,count(*) filter(where passed) as passes,count(distinct day) as days,
   count(distinct game_id) filter(where passed) as explored,
   count(distinct game_id) filter(where passed and difficulty='hard') as hard,
   count(distinct day) filter(where to_char(day,'YYYY-MM')=month_key) as monthly,
   coalesce(bool_or(a.passed and exists(select 1 from activity b where b.game_id=a.game_id and b.passed=false and b.finalized_at<a.started_at)),false)::int as comeback
  from activity a
 ) select to_jsonb(stats) into m from stats;
 select jsonb_agg(jsonb_build_object('id',id,'title',title,'group',category,'symbol',symbol,'description',description,'target',target,'value',least(target,(m->>metric)::int),'period',case when id='monthly8' then month_key else 'lifetime' end) order by position) into defs
 from (values
 (1,'first','첫 집중의 순간','시작','✦','정답 여부와 관계없이 경기 1회 완주','finishes',1),
 (2,'pass','첫 번째 발견','시작','◎','미션 1회 통과','passes',1),
 (3,'days3','다시 만난 집중','습관','III','서로 다른 3일에 경기 완주','days',3),
 (4,'days7','일곱 날의 발자국','습관','VII','서로 다른 7일에 경기 완주','days',7),
 (5,'days30','서른 날의 여정','습관','XXX','서로 다른 30일에 경기 완주','days',30),
 (6,'explore3','집중 탐험가','탐험','◇','서로 다른 프로그램 3개 통과','explored',3),
 (7,'explore10','넓어지는 시야','탐험','✧','서로 다른 프로그램 10개 통과','explored',10),
 (8,'explore20','스무 개의 발견','탐험','♜','모든 프로그램 20개 통과','explored',20),
 (9,'hard1','깊은 집중의 문','도전','▲','어려움 프로그램 1개 통과','hard',1),
 (10,'hard3','어려움 개척자','도전','△','서로 다른 어려움 프로그램 3개 통과','hard',3),
 (11,'comeback','다시 해낸 순간','도전','↗','실패한 프로그램을 다시 시작해 통과','comeback',1),
 (12,'monthly8','이달의 집중 여정','월간','◈','이번 달 서로 다른 8일에 경기 완주','monthly',8)
 ) v(position,id,title,category,symbol,description,metric,target);
 with added as (
 insert into public.focus_gold_badge_awards(player_key,badge_id,period_key)
 select k,b->>'id',b->>'period' from jsonb_array_elements(defs) b
 where k<>'' and (b->>'value')::int >= (b->>'target')::int
 on conflict do nothing returning badge_id,period_key,earned_at
 ) select coalesce(jsonb_agg(to_jsonb(added)),'[]'::jsonb) into fresh from added;
 select coalesce(jsonb_agg(to_jsonb(a) - 'player_key' order by earned_at desc),'[]'::jsonb) into awards from public.focus_gold_badge_awards a where player_key=k;
 return jsonb_build_object('month',month_key,'metrics',m,'definitions',defs,'awards',awards,'newAwards',fresh);
end; $$;
revoke all on function public.focus_gold_badges(text) from public,anon,authenticated;
grant execute on function public.focus_gold_badges(text) to service_role;
