create table public.focus_gold_accounts(
 id uuid primary key default gen_random_uuid(),user_id uuid unique references auth.users(id) on delete cascade,
 phone text not null unique check(phone ~ '^010[0-9]{8}$'),display_name text not null check(char_length(display_name) between 1 and 20),
 created_at timestamptz not null default now()
);
create table public.focus_gold_auth_requests(id bigint generated always as identity primary key,ip_hash text not null,phone_hash text not null,created_at timestamptz not null default now());
create index focus_gold_auth_requests_recent on public.focus_gold_auth_requests(created_at,ip_hash,phone_hash);
alter table public.focus_gold_accounts enable row level security;
alter table public.focus_gold_auth_requests enable row level security;
revoke all on public.focus_gold_accounts,public.focus_gold_auth_requests from anon,authenticated;
grant all on public.focus_gold_accounts,public.focus_gold_auth_requests to service_role;
grant usage,select on sequence public.focus_gold_auth_requests_id_seq to service_role;
alter table public.focus_gold_attempts add column player_key text;
create index focus_gold_attempts_account on public.focus_gold_attempts(player_key,finalized_at) where player_key is not null;
create function public.focus_gold_auth_limit(p_ip text,p_phone text) returns boolean language plpgsql security invoker set search_path='' as $$
begin
 perform pg_advisory_xact_lock(67329411);
 delete from public.focus_gold_auth_requests where created_at<now()-interval '1 day';
 if (select count(*) from public.focus_gold_auth_requests where created_at>now()-interval '15 minutes' and ip_hash=p_ip)>=30
 or (select count(*) from public.focus_gold_auth_requests where created_at>now()-interval '15 minutes' and phone_hash=p_phone)>=10 then return false;end if;
 insert into public.focus_gold_auth_requests(ip_hash,phone_hash) values(p_ip,p_phone);return true;
end;$$;
revoke all on function public.focus_gold_auth_limit(text,text) from public,anon,authenticated;
grant execute on function public.focus_gold_auth_limit(text,text) to service_role;

create or replace function public.focus_gold_finish(p_id uuid,p_token_hash text,p_selected jsonb) returns jsonb language plpgsql security invoker set search_path='' as $$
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
 player:=coalesce(a.player_key,public.focus_gold_name_key(a.player_name));day_key:=(a.finalized_at at time zone 'Asia/Seoul')::date;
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


create or replace function public.focus_gold_badges(p_name text) returns jsonb language plpgsql security invoker set search_path='' as $$
declare k text:=public.focus_gold_name_key(p_name); m jsonb; defs jsonb; fresh jsonb; awards jsonb;
 month_key text:=to_char(now() at time zone 'Asia/Seoul','YYYY-MM');
begin
 perform pg_advisory_xact_lock(hashtextextended('focus-gold-badges:'||k,0));
 with activity as (
  select a.*,g.difficulty,(a.finalized_at at time zone 'Asia/Seoul')::date as day
  from public.focus_gold_attempts a join public.focus_gold_programs g on g.id=a.game_id
  where coalesce(a.player_key,public.focus_gold_name_key(a.player_name))=k and k<>'' and a.finalized_at is not null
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
