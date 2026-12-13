-- Integration test fixtures are always rolled back; existing participant data is preserved.
begin;
do $$
declare prefix text:='pt_'||substr(replace(gen_random_uuid()::text,'-',''),1,10);who text; who2 text; aid uuid; aid2 uuid; aid3 uuid; early uuid; r jsonb; total integer; wk date:='2000-01-03'; day_key date:=(now() at time zone 'Asia/Seoul')::date;
begin
 who:=prefix||'a';who2:=prefix||'b';
 if public.focus_gold_name_key(' A b ')<>'ab' or public.focus_gold_name_key(' 가 나 ')<>'가나' then raise exception 'name normalization failed';end if;
 if ('2026-12-12 14:59:59+00'::timestamptz at time zone 'Asia/Seoul')::date<>date '2026-12-12' or ('2026-12-12 15:00:00+00'::timestamptz at time zone 'Asia/Seoul')::date<>date '2026-12-13' then raise exception 'KST midnight failed';end if;
 perform public.focus_gold_points_snapshot(who,'count-1');
 if exists(select 1 from public.focus_gold_point_events where player_key=who) then raise exception 'viewing awarded points';end if;
 insert into public.focus_gold_attempts(game_id,player_name,token_hash,ip_hash,answers,min_duration_ms) values('count-1',who,'fixture-token','fixture-ip','[7]',0) returning id into aid;
 r:=public.focus_gold_finish(aid,'fixture-token','[0]');
 if (r->>'correct')::boolean or not (r->>'dailyAdded')::boolean or (r->>'pointsTotal')::integer<>1 then raise exception 'wrong answer daily point failed: %',r;end if;
 if exists(select 1 from public.focus_gold_program_days where player_key=who) then raise exception 'wrong answer entered ranking';end if;
 r:=public.focus_gold_finish(aid,'fixture-token','[7]');
 if (r->>'dailyAdded')::boolean or (r->>'correct')::boolean then raise exception 'duplicate changed first answer or awarded twice';end if;
 insert into public.focus_gold_attempts(game_id,player_name,token_hash,ip_hash,answers,min_duration_ms) values('count-1',upper(who),'fixture-token','fixture-ip','[7]',0) returning id into aid2;
 r:=public.focus_gold_finish(aid2,'fixture-token','[7]');
 if not (r->>'correct')::boolean or (r->>'dailyAdded')::boolean or (r->>'pointsTotal')::integer<>1 then raise exception 'same-name daily cap failed';end if;
 insert into public.focus_gold_attempts(game_id,player_name,token_hash,ip_hash,answers,min_duration_ms) values('count-1',who,'fixture-token','fixture-ip','[7]',0) returning id into aid3;
 perform public.focus_gold_finish(aid3,'fixture-token','[7]');
 if (select count(*) from public.focus_gold_program_days where player_key=who and game_id='count-1' and play_day=day_key)<>1 then raise exception 'repeat win counted twice';end if;
 insert into public.focus_gold_attempts(game_id,player_name,token_hash,ip_hash,answers,min_duration_ms) values('count-2',who,'fixture-token','fixture-ip','[10]',0) returning id into aid3;
 r:=public.focus_gold_finish(aid3,'fixture-token','[10]');
 if (r->>'pointsTotal')::integer<>1 then raise exception 'different program bypassed daily cap';end if;
 if (select count(*) from public.focus_gold_program_days where player_key=who and play_day=day_key)<>2 then raise exception 'program rankings not separated';end if;
 insert into public.focus_gold_attempts(game_id,player_name,token_hash,ip_hash,answers,min_duration_ms) values('count-1',who2,'fixture-token','fixture-ip','[7]',999999) returning id into early;
 begin perform public.focus_gold_finish(early,'fixture-token','[7]');raise exception 'EARLY_ACCEPTED';exception when others then if sqlerrm='EARLY_ACCEPTED' then raise;end if;end;
 if exists(select 1 from public.focus_gold_point_events where player_key=who2) then raise exception 'incomplete game awarded points';end if;
 begin perform public.focus_gold_finish(aid2,'bad-token','[7]');raise exception 'TOKEN_ACCEPTED';exception when invalid_authorization_specification then null;end;
 insert into public.focus_gold_program_days(player_key,game_id,play_day,display_name,first_pass_at)
 select prefix||'winner','gold-3',wk+d,prefix||'winner',(wk+d)::timestamp at time zone 'Asia/Seoul' from generate_series(0,2) d;
 insert into public.focus_gold_program_days(player_key,game_id,play_day,display_name,first_pass_at)
 select prefix||'second','gold-3',wk+d,prefix||'second',(wk+d)::timestamp at time zone 'Asia/Seoul' from generate_series(0,1) d;
 insert into public.focus_gold_program_days values(prefix||'third','gold-3',wk,prefix||'third',wk::timestamp at time zone 'Asia/Seoul');
 insert into public.focus_gold_program_days values(prefix||'fourth','gold-3',wk,prefix||'fourth',(wk::timestamp at time zone 'Asia/Seoul')+interval '1 second');
 perform public.focus_gold_settle_weeks();perform public.focus_gold_settle_weeks();
 if (select coalesce(sum(points),0) from public.focus_gold_point_events where player_key=prefix||'winner')<>10 then raise exception 'gold payout failed';end if;
 if (select coalesce(sum(points),0) from public.focus_gold_point_events where player_key=prefix||'second')<>6 then raise exception 'silver payout failed';end if;
 if (select coalesce(sum(points),0) from public.focus_gold_point_events where player_key=prefix||'third')<>3 then raise exception 'bronze or tie-break failed';end if;
 if exists(select 1 from public.focus_gold_point_events where player_key=prefix||'fourth') then raise exception 'fourth place rewarded';end if;
 if (select count(*) from public.focus_gold_point_events where week_start=wk and game_id='gold-3')<>3 then raise exception 'settlement duplicated';end if;
end $$;
select 'PASS: daily cap, normalized names, actual-play gate, wrong answers, program separation, duplicate retries, KST midnight, weekly podium and idempotent settlement' as result;
rollback;
