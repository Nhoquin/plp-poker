do $$
declare v_src text;v_old text;v_new text;
begin
 select pg_get_functiondef('public.plp_admin_start_stage_clock(uuid)'::regprocedure) into v_src;
 v_old:=E'remaining_seconds = 1200,\n      running = true,';
 v_new:=E'remaining_seconds = case when v_field <= 3 then 600 else 1200 end,\n      level_seconds = case when v_field <= 3 then 600 else 1200 end,\n      running = true,';
 if position(v_old in v_src)=0 then raise exception 'Nao localizei o bloco do relogio em plp_admin_start_stage_clock'; end if;
 execute replace(v_src,v_old,v_new);
end $$;
do $$
declare v_src text;v_old text;v_new text;
begin
 select pg_get_functiondef('public.plp_admin_close_stage_list(uuid)'::regprocedure) into v_src;
 v_old:=E'remaining_seconds = 1200,\n      running = false,';
 v_new:=E'remaining_seconds = 1200,\n      level_seconds = 1200,\n      running = false,';
 if position(v_old in v_src)=0 then raise exception 'Nao localizei o reset de blinds'; end if;
 execute replace(v_src,v_old,v_new);
end $$;