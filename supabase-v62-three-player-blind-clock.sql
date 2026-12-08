
-- PLP Poker V62: aceleracao sincronizada das blinds na mesa final de 3 jogadores.
create or replace function public.plp_v62_shorten_clock_to_final_table()
returns void language plpgsql security invoker set search_path='' as $$
declare v public.clock_state%rowtype; v_elapsed integer;v_level integer;v_remaining integer;v_round integer;
begin
 select * into v from public.clock_state where id='main' for update;
 if not found or not v.running or v.level_seconds<=600 then return; end if;
 v_round:=greatest(60,coalesce(v.level_seconds,1200));
 v_level:=v.level;
 v_remaining:=v.remaining_seconds;
 v_elapsed:=greatest(0,floor(extract(epoch from (clock_timestamp()-v.started_at)))::integer);
 while v_elapsed >= v_remaining and v_level < 14 loop
   v_elapsed:=v_elapsed-v_remaining;
   v_level:=v_level+1;
   v_remaining:=v_round;
 end loop;
 v_remaining:=greatest(0,v_remaining-v_elapsed);
 update public.clock_state set
  level=v_level,
  remaining_seconds=least(v_remaining,600),
  level_seconds=600,
  started_at=clock_timestamp(),
  updated_at=clock_timestamp()
 where id='main';
 insert into public.audit_logs(user_id,action,entity_type,entity_id,details)
 values(null,'clock_final_three_speed','clock_state','main',jsonb_build_object(
 'level',v_level,'remaining_when_triggered',v_remaining,'new_level_seconds',600));
end;$$;

create or replace function public.plp_v62_on_elimination_shorten_clock()
returns trigger language plpgsql security invoker set search_path='' as $$
declare v_count integer;
begin
 if not (new.eliminated_at is distinct from old.eliminated_at or
         new.elimination_order is distinct from old.elimination_order or
         new.finish_position is distinct from old.finish_position) then
   return new;
 end if;
 if not exists (
   select 1 from public.stages s
   join public.league_state ls on ls.active_stage_id=s.id and ls.id='main'
   where s.id=new.stage_id and s.status='open' and s.game_started
 ) then return new; end if;
 select count(*) into v_count from public.stage_entries e
  where e.stage_id=new.stage_id and e.eliminated_at is null
   and e.elimination_order is null and e.finish_position is null;
 if v_count=3 then perform public.plp_v62_shorten_clock_to_final_table(); end if;
 return new;
end;$$;
drop trigger if exists plp_v62_elimination_blind_speed on public.stage_entries;
create trigger plp_v62_elimination_blind_speed after update of eliminated_at,elimination_order,finish_position
on public.stage_entries for each row execute function public.plp_v62_on_elimination_shorten_clock();

create or replace function public.plp_v62_clock_start_speed()
returns trigger language plpgsql security invoker set search_path='' as $$
declare v_count integer;
begin
 if pg_trigger_depth()>1 or not new.running or old.running then return new; end if;
 select count(*) into v_count
 from public.stage_entries e
 join public.stages s on s.id=e.stage_id
 join public.league_state ls on ls.active_stage_id=s.id and ls.id='main'
 where s.status='open' and s.game_started and
 e.eliminated_at is null and e.elimination_order is null and e.finish_position is null;
 if v_count=3 then
  perform public.plp_v62_shorten_clock_to_final_table();
 end if;
 return new;
end;$$;
drop trigger if exists plp_v62_start_clock_speed on public.clock_state;
create trigger plp_v62_start_clock_speed after update of running
on public.clock_state for each row execute function public.plp_v62_clock_start_speed();

-- O projetor prefere um amistoso ativo, sem classifica-lo em nenhum BR.
create or replace function public.plp_public_projector_snapshot()
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 v_clock public.clock_state%rowtype;v_stage public.stages%rowtype;
 v_friendly public.plp_friendlies%rowtype;v_field integer:=0;v_active integer:=0;
 v_label jsonb;
begin
 select * into v_clock from public.clock_state where id='main' limit 1;
 select f.* into v_friendly from public.league_state ls
 join public.plp_friendlies f on f.id=ls.active_friendly_id
 where ls.id='main' and f.status='playing' limit 1;
 if found then
   v_field:=jsonb_array_length(v_friendly.participants);
   v_active:=v_field;
   v_label:=jsonb_build_object(
      'id',v_friendly.id,'season',extract(year from v_friendly.played_on)::integer,
      'championship','amistoso','stage_number',1,'title',v_friendly.title,
      'stage_date',v_friendly.played_on,'status','open',
      'host_name',null,'location',v_friendly.location,
      'game_started',true,'registration_closed',true
   );
 else
   select s.* into v_stage from public.league_state ls
   join public.stages s on s.id=ls.active_stage_id where ls.id='main' limit 1;
   if v_stage.id is not null then
     select count(*)::integer,count(*) filter(
       where e.eliminated_at is null and e.elimination_order is null and e.finish_position is null
     )::integer into v_field,v_active
     from public.stage_entries e where e.stage_id=v_stage.id;
     v_label:=jsonb_build_object(
      'id',v_stage.id,'season',v_stage.season,'championship',v_stage.championship,
      'stage_number',v_stage.stage_number,'stage_date',v_stage.stage_date,
      'status',v_stage.status,'host_name',v_stage.host_name,'location',v_stage.location,
      'game_started',v_stage.game_started,'registration_closed',v_stage.registration_closed
     );
   end if;
 end if;
 return jsonb_build_object(
  'server_now',clock_timestamp(),
  'clock', case when v_clock.id is null then null else jsonb_build_object(
     'id',v_clock.id,'level',v_clock.level,
     'remaining_seconds',v_clock.remaining_seconds,
     'level_seconds',v_clock.level_seconds,
     'running',v_clock.running,'started_at',v_clock.started_at,'updated_at',v_clock.updated_at
  ) end,
  'stage',v_label,'field',v_field,'active_players',v_active
 );
end;$$;

-- Manter a politica publica atual, mas impedir outros papeis de executar funcoes de trigger.
revoke all on function public.plp_v62_shorten_clock_to_final_table() from public,anon,authenticated;
revoke all on function public.plp_v62_on_elimination_shorten_clock() from public,anon,authenticated;
revoke all on function public.plp_v62_clock_start_speed() from public,anon,authenticated;
revoke all on function public.plp_public_projector_snapshot() from public;
grant execute on function public.plp_public_projector_snapshot() to anon,authenticated;
notify pgrst,'reload schema';
