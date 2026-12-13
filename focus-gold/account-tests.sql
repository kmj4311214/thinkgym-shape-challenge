begin;
do $$
declare g text; a uuid; b uuid; r jsonb;
begin
 select id into g from public.focus_gold_programs where config->>'mode'='count' limit 1;
 insert into public.focus_gold_attempts(game_id,player_name,player_key,token_hash,ip_hash,answers,min_duration_ms,started_at)
 values(g,'동명이인검증','account:test-alpha','account-test','test','[7]',0,now()-interval '1 minute') returning id into a;
 insert into public.focus_gold_attempts(game_id,player_name,player_key,token_hash,ip_hash,answers,min_duration_ms,started_at)
 values(g,'동명이인검증','account:test-beta','account-test','test','[7]',0,now()-interval '1 minute') returning id into b;
 perform public.focus_gold_finish(a,'account-test','[7]');
 perform public.focus_gold_finish(a,'account-test','[0]');
 r:=public.focus_gold_points_snapshot('account:test-alpha',g);
 if (r->'participant'->>'total')::int<>1 then raise exception 'account daily duplicate'; end if;
 r:=public.focus_gold_points_snapshot('account:test-beta',g);
 if (r->'participant'->>'total')::int<>0 then raise exception 'same name shared points'; end if;
 r:=public.focus_gold_badges('account:test-alpha');
 if jsonb_array_length(r->'awards')<>2 then raise exception 'account missing badges';end if;
 r:=public.focus_gold_badges('account:test-beta');
 if jsonb_array_length(r->'awards')<>0 then raise exception 'same name shared badges';end if;
 perform public.focus_gold_finish(b,'account-test','[7]');
 r:=public.focus_gold_points_snapshot('account:test-beta',g);
 if (r->'participant'->>'total')::int<>1 then raise exception 'second account no own point'; end if;
 if has_table_privilege('anon','public.focus_gold_accounts','SELECT') or has_table_privilege('authenticated','public.focus_gold_accounts','SELECT') then raise exception 'phone profiles exposed';end if;
end $$;
rollback;
