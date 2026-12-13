begin;
-- All fixtures and the temporary rollout date change are rolled back.
update public.focus_gold_point_settings set launched_at=now()-interval '100 days';
do $$
declare n text:='배지검증_rollback'; g text; h text; b jsonb; amount int;
begin
 select id into g from public.focus_gold_programs where difficulty='easy' limit 1;
 b:=public.focus_gold_badges(n);
 if jsonb_array_length(b->'awards')<>0 then raise exception 'visit awarded badge'; end if;
 insert into public.focus_gold_attempts(game_id,player_name,token_hash,ip_hash,answers,min_duration_ms,started_at)
 values(g,n,'test','test','[0]',0,now()-interval '1 minute');
 b:=public.focus_gold_badges(n);
 if (b->'metrics'->>'finishes')::int<>0 then raise exception 'unfinished counted'; end if;
 insert into public.focus_gold_attempts(game_id,player_name,token_hash,ip_hash,answers,min_duration_ms,started_at,finalized_at,passed)
 values(g,n,'test','test','[0]',0,now()-interval '10 minutes',now()-interval '9 minutes',false);
 b:=public.focus_gold_badges(n);
 if jsonb_array_length(b->'awards')<>1 or b->'awards'->0->>'badge_id'<>'first' then raise exception 'wrong answer skill award'; end if;
 insert into public.focus_gold_attempts(game_id,player_name,token_hash,ip_hash,answers,min_duration_ms,started_at,finalized_at,passed)
 select g,n,'test','test','[0]',0,now()-interval '7 minutes',now()-interval '6 minutes',true from generate_series(1,5);
 b:=public.focus_gold_badges(n);
 if (b->'metrics'->>'explored')::int<>1 or (b->'metrics'->>'days')::int<>1 or (b->'metrics'->>'comeback')::int<>1 then raise exception 'repeat or comeback error'; end if;
 for h in select id from public.focus_gold_programs where difficulty='hard' limit 3 loop
 insert into public.focus_gold_attempts(game_id,player_name,token_hash,ip_hash,answers,min_duration_ms,started_at,finalized_at,passed)
 values(h,n,'test','test','[0]',0,now()-interval '5 minutes',now()-interval '4 minutes',true);
 end loop;
 -- Eight distinct days inside the current KST calendar month.
 insert into public.focus_gold_attempts(game_id,player_name,token_hash,ip_hash,answers,min_duration_ms,started_at,finalized_at,passed)
 select g,n,'test','test','[0]',0,((date_trunc('month',now() at time zone 'Asia/Seoul')+i*interval '1 day'+interval '12 hours') at time zone 'Asia/Seoul')-interval '1 minute',
 (date_trunc('month',now() at time zone 'Asia/Seoul')+i*interval '1 day'+interval '12 hours') at time zone 'Asia/Seoul',false from generate_series(0,7) i;
 b:=public.focus_gold_badges(n);
 if (b->'metrics'->>'hard')::int<>3 or (b->'metrics'->>'monthly')::int<8 then raise exception 'hard/month metrics'; end if;
 if not exists(select 1 from public.focus_gold_badge_awards where player_key=public.focus_gold_name_key(n) and badge_id='monthly8' and period_key=to_char(now() at time zone 'Asia/Seoul','YYYY-MM')) then raise exception 'monthly badge missing'; end if;
 b:=public.focus_gold_badges('배지검증_ rollback');
 if jsonb_array_length(b->'newAwards')<>0 then raise exception 'duplicate award / normalization'; end if;
 select count(*) into amount from public.focus_gold_badge_awards where player_key=public.focus_gold_name_key(n);
 delete from public.focus_gold_attempts where player_name=n;
 b:=public.focus_gold_badges(n);
 if jsonb_array_length(b->'awards')<>amount then raise exception 'permanent badges lost'; end if;
 if has_table_privilege('anon','public.focus_gold_badge_awards','INSERT') or has_function_privilege('anon','public.focus_gold_badges(text)','EXECUTE') then raise exception 'public write exposed'; end if;
end $$;
rollback;
