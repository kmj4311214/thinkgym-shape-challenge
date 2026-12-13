begin;
do $$
declare s jsonb; d jsonb; k text; g text;
begin
 if has_table_privilege('anon','public.focus_gold_admins','SELECT') or has_table_privilege('authenticated','public.focus_gold_admin_logins','SELECT') then raise exception 'admin membership exposed';end if;
 if has_function_privilege('anon','public.focus_gold_admin_snapshot(text,integer,integer,text,text)','EXECUTE') or has_function_privilege('authenticated','public.focus_gold_admin_detail(text,integer)','EXECUTE') then raise exception 'admin rpc exposed';end if;
 s:=public.focus_gold_admin_snapshot('NO-MATCH-ADMIN-TEST',0,0,'points',null);
 if (s->>'total')::int<>0 or jsonb_array_length(s->'people')<>0 then raise exception 'search mismatch';end if;
 s:=public.focus_gold_admin_snapshot('',0,1000000,'points',null);
 if jsonb_array_length(s->'people')<>0 then raise exception 'pagination mismatch';end if;
 s:=public.focus_gold_admin_snapshot('',0,0,'points',null);
 if jsonb_array_length(s->'people')>25 then raise exception 'page cap';end if;
 if (s->'people')::text like '%token_hash%' or (s->'people')::text like '%ip_hash%' then raise exception 'secrets in projection';end if;
 select player_key into k from public.focus_gold_admin_players limit 1;
 if k is not null then
 d:=public.focus_gold_admin_detail(k,0);
 if jsonb_array_length(d->'programs')<>20 then raise exception 'program count';end if;
 if (d->'history')::text like '%token_hash%' or (d->'history')::text like '%ip_hash%' or (d->'history')::text like '%answers%' then raise exception 'private attempt data leaked';end if;
 end if;
 select id into g from public.focus_gold_programs limit 1;
 insert into public.focus_gold_attempts(game_id,player_name,token_hash,ip_hash,answers,min_duration_ms)
 select g,'관리목록검증'||i,'test','test','[0]',0 from generate_series(1,27) i;
 s:=public.focus_gold_admin_snapshot('관리목록검증',0,0,'points',null);
 if (s->>'total')::int<>27 or jsonb_array_length(s->'people')<>25 then raise exception 'first page mismatch';end if;
 s:=public.focus_gold_admin_snapshot('관리목록검증',0,25,'points',null);
 if jsonb_array_length(s->'people')<>2 then raise exception 'second page mismatch';end if;
end $$;
rollback;
