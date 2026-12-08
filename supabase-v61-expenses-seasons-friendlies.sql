-- PLP V61 reproducible schema. Add this migration before V62/V63.
create table if not exists public.plp_expenses(
 id uuid primary key default gen_random_uuid(),description text not null check(char_length(btrim(description)) between 3 and 180),
 total_amount numeric(12,2) not null check(total_amount>0),installment_count integer not null check(installment_count between 1 and 60),
 first_due_date date not null,notes text,created_at timestamptz not null default now(),
 created_by uuid references auth.users(id));
create table if not exists public.plp_expense_installments(
 id uuid primary key default gen_random_uuid(),expense_id uuid not null references public.plp_expenses(id) on delete restrict,
 installment_number integer not null check(installment_number>=1),due_date date not null,
 amount numeric(12,2) not null check(amount>0),paid_on date,created_at timestamptz not null default now(),
 unique(expense_id,installment_number));
create index if not exists plp_expense_installments_due_idx on public.plp_expense_installments(due_date,paid_on);
create table if not exists public.plp_seasons(
 season integer primary key check(season between 2000 and 2100),status text not null default 'open' check(status in('open','closed')),
 special_final_label text,closure_note text,closed_at timestamptz,closed_by uuid references auth.users(id),
 updated_at timestamptz not null default now());
insert into public.plp_seasons(season,status) values(2026,'open') on conflict(season) do nothing;
create table if not exists public.plp_friendlies(
 id uuid primary key default gen_random_uuid(),title text not null check(char_length(btrim(title)) between 3 and 100),
 played_on date not null,location text,participants jsonb not null default '[]'::jsonb,
 winner text,status text not null default 'scheduled' check(status in('scheduled','playing','finished')),
 notes text,previous_stage_id uuid references public.stages(id),started_at timestamptz,finished_at timestamptz,
 created_at timestamptz not null default now(),created_by uuid references auth.users(id));
alter table public.league_state add column if not exists active_friendly_id uuid references public.plp_friendlies(id);
alter table public.clock_state add column if not exists level_seconds integer not null default 1200 check(level_seconds between 60 and 3600);
alter table public.plp_expenses enable row level security;
alter table public.plp_expense_installments enable row level security;
alter table public.plp_seasons enable row level security;
alter table public.plp_friendlies enable row level security;
drop policy if exists plp_expenses_read on public.plp_expenses;
create policy plp_expenses_read on public.plp_expenses for select to anon,authenticated using(true);
drop policy if exists plp_expenses_admin on public.plp_expenses;
create policy plp_expenses_admin on public.plp_expenses for all to authenticated
 using((select public.is_plp_admin())) with check((select public.is_plp_admin()));
drop policy if exists plp_installments_read on public.plp_expense_installments;
create policy plp_installments_read on public.plp_expense_installments for select to anon,authenticated using(true);
drop policy if exists plp_installments_admin on public.plp_expense_installments;
create policy plp_installments_admin on public.plp_expense_installments for all to authenticated
 using((select public.is_plp_admin())) with check((select public.is_plp_admin()));
drop policy if exists plp_seasons_read on public.plp_seasons;
create policy plp_seasons_read on public.plp_seasons for select to anon,authenticated using(true);
drop policy if exists plp_seasons_admin on public.plp_seasons;
create policy plp_seasons_admin on public.plp_seasons for all to authenticated
 using((select public.is_plp_admin())) with check((select public.is_plp_admin()));
drop policy if exists plp_friendlies_read on public.plp_friendlies;
create policy plp_friendlies_read on public.plp_friendlies for select to anon,authenticated using(true);
drop policy if exists plp_friendlies_admin on public.plp_friendlies;
create policy plp_friendlies_admin on public.plp_friendlies for all to authenticated
 using((select public.is_plp_admin())) with check((select public.is_plp_admin()));
revoke all on public.plp_expenses,public.plp_expense_installments,public.plp_seasons,public.plp_friendlies
 from public,anon,authenticated;
grant select on public.plp_expenses,public.plp_expense_installments,public.plp_seasons,public.plp_friendlies to anon,authenticated;
grant insert,update on public.plp_expenses,public.plp_expense_installments,public.plp_seasons,public.plp_friendlies to authenticated;

CREATE OR REPLACE FUNCTION public.plp_admin_create_expense(p_description text, p_total numeric, p_installments integer, p_first_due date, p_notes text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_id uuid; v_each numeric(12,2); v_last numeric(12,2); v_i integer;
begin
 if not public.is_plp_admin() then raise exception 'Somente administradores'; end if;
 if p_description is null or char_length(btrim(p_description)) not between 3 and 180
    or p_total is null or p_total<=0 or p_total>99999999.99
    or p_installments is null or p_installments not between 1 and 60 or p_first_due is null
    or (p_notes is not null and char_length(p_notes)>1500)
 then raise exception 'Informe despesa, valor, data e numero de parcelas validos'; end if;
 if p_total < (p_installments::numeric * 0.01) then
   raise exception 'O valor total deve ser pelo menos R$ 0,01 por parcela'; end if;
 v_each := trunc(p_total / p_installments,2);
 v_last := round(p_total - v_each * (p_installments-1),2);
 insert into public.plp_expenses(description,total_amount,installment_count,first_due_date,notes,created_by)
 values(btrim(p_description),round(p_total,2),p_installments,p_first_due,nullif(btrim(coalesce(p_notes,'')),''),auth.uid())
 returning id into v_id;
 for v_i in 1..p_installments loop
   insert into public.plp_expense_installments(expense_id,installment_number,due_date,amount)
   values(v_id,v_i,((p_first_due + make_interval(months => v_i-1))::date),
          case when v_i=p_installments then v_last else v_each end);
 end loop;
 insert into public.audit_logs(user_id,action,entity_type,entity_id,details)
 values(auth.uid(),'create_expense','plp_expense',v_id::text,
 jsonb_build_object('description',p_description,'amount',p_total,'installments',p_installments,'first_due',p_first_due));
 return v_id;
end;$function$


CREATE OR REPLACE FUNCTION public.plp_admin_create_friendly(p_title text, p_played_on date, p_location text, p_participants jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_id uuid;v_names text[];v_count integer;v_unique integer;
begin
 if not public.is_plp_admin() then raise exception 'Somente administradores'; end if;
 if p_title is null or char_length(btrim(p_title)) not between 3 and 100 or p_played_on is null
    or p_participants is null or jsonb_typeof(p_participants)<>'array'
 then raise exception 'Nome, data e participantes invalidos'; end if;
 select array_agg(btrim(value)),count(*),count(distinct lower(btrim(value)))
 into v_names,v_count,v_unique from jsonb_array_elements_text(p_participants);
 if v_count not between 2 and 40 or v_unique<>v_count
    or exists(select 1 from unnest(v_names) n where char_length(n) not between 2 and 100)
 then raise exception 'Informe 2 a 40 jogadores diferentes'; end if;
 insert into public.plp_friendlies(title,played_on,location,participants,created_by)
 values(btrim(p_title),p_played_on,nullif(btrim(coalesce(p_location,'')),''),to_jsonb(v_names),auth.uid())
 returning id into v_id;
 insert into public.audit_logs(user_id,action,entity_type,entity_id,details)
 values(auth.uid(),'create_friendly','friendly',v_id::text,
 jsonb_build_object('title',p_title,'players',v_count,'date',p_played_on));
 return v_id;
end;$function$


CREATE OR REPLACE FUNCTION public.plp_admin_finish_friendly(p_id uuid, p_winner text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v public.plp_friendlies%rowtype;
begin
 if not public.is_plp_admin() then raise exception 'Somente administradores'; end if;
 select * into v from public.plp_friendlies where id=p_id for update;
 if not found or v.status<>'playing' then raise exception 'O amistoso nao esta em andamento'; end if;
 if not exists (select 1 from jsonb_array_elements_text(v.participants) name where name=trim(p_winner)) then
  raise exception 'O vencedor deve estar na lista de participantes'; end if;
 update public.plp_friendlies set status='finished',winner=btrim(p_winner),finished_at=now() where id=p_id;
 update public.clock_state set running=false,started_at=null,updated_at=clock_timestamp() where id='main';
 update public.league_state set active_friendly_id=null,active_stage_id=v.previous_stage_id,
 live_text=null,updated_at=now(),updated_by=auth.uid() where id='main' and active_friendly_id=p_id;
 insert into public.audit_logs(user_id,action,entity_type,entity_id,details)
 values(auth.uid(),'finish_friendly','friendly',p_id::text,jsonb_build_object('winner',p_winner));
 return jsonb_build_object('ok',true,'winner',p_winner);
end;$function$


CREATE OR REPLACE FUNCTION public.plp_admin_set_expense_paid(p_installment_id uuid, p_paid_on date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v public.plp_expense_installments%rowtype;
begin
 if not public.is_plp_admin() then raise exception 'Somente administradores'; end if;
 update public.plp_expense_installments set paid_on=p_paid_on where id=p_installment_id returning * into v;
 if not found then raise exception 'Parcela nao encontrada'; end if;
 insert into public.audit_logs(user_id,action,entity_type,entity_id,details)
 values(auth.uid(),'update_expense_payment','plp_expense_installment',v.id::text,
 jsonb_build_object('paid_on',v.paid_on,'amount',v.amount,'expense',v.expense_id));
 return to_jsonb(v);
end;$function$


CREATE OR REPLACE FUNCTION public.plp_admin_set_season_status(p_season integer, p_close boolean, p_special_final text DEFAULT NULL::text, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_closed integer; v_total integer; v_status text;
begin
 if not public.is_plp_admin() then raise exception 'Somente administradores'; end if;
 if p_season not between 2000 and 2100 or p_close is null
  or char_length(coalesce(p_special_final,''))>140 or char_length(coalesce(p_note,''))>1500
 then raise exception 'Parametros invalidos'; end if;
 select count(*),count(*) filter(where status not in('finalized','cancelled'))
 into v_total,v_closed from public.stages where season=p_season;
 if p_close and (v_total=0 or v_closed>0) then
   raise exception 'Nao e possivel encerrar: existem etapas abertas ou nao ha etapas'; end if;
 insert into public.plp_seasons(season,status,special_final_label,closure_note,closed_at,closed_by)
 values(p_season,case when p_close then 'closed' else 'open' end,
 nullif(btrim(coalesce(p_special_final,'')),''),nullif(btrim(coalesce(p_note,'')),''),
 case when p_close then now() else null end,case when p_close then auth.uid() else null end)
 on conflict(season) do update set
 status=excluded.status,
 special_final_label=case when p_close then excluded.special_final_label else public.plp_seasons.special_final_label end,
 closure_note=case when p_close then excluded.closure_note else public.plp_seasons.closure_note end,
 closed_at=excluded.closed_at, closed_by=excluded.closed_by, updated_at=now()
 returning status into v_status;
 insert into public.audit_logs(user_id,action,entity_type,entity_id,details)
 values(auth.uid(),case when p_close then 'close_season' else 'reopen_season' end,'season',p_season::text,
 jsonb_build_object('special_final',p_special_final,'note',p_note,'stages',v_total));
 return jsonb_build_object('season',p_season,'status',v_status,'stages',v_total);
end;$function$


CREATE OR REPLACE FUNCTION public.plp_admin_start_friendly(p_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v public.plp_friendlies%rowtype;v_previous uuid;v_seconds integer;
begin
 if not public.is_plp_admin() then raise exception 'Somente administradores'; end if;
 select * into v from public.plp_friendlies where id=p_id for update;
 if not found or v.status<>'scheduled' then raise exception 'Amistoso inexistente ou ja iniciado'; end if;
 if exists(select 1 from public.plp_friendlies where status='playing') then
   raise exception 'Ha outro amistoso em andamento'; end if;
 if exists(select 1 from public.stages s join public.league_state l on l.active_stage_id=s.id
            where l.id='main' and s.status='open' and s.game_started) then
   raise exception 'Existe uma etapa oficial em andamento'; end if;
 select active_stage_id into v_previous from public.league_state where id='main' for update;
 v_seconds:=case when jsonb_array_length(v.participants)<=3 then 600 else 1200 end;
 update public.plp_friendlies set status='playing',started_at=now(),previous_stage_id=v_previous where id=p_id;
 update public.league_state set active_friendly_id=p_id,active_stage_id=null,live_text='Amistoso em andamento',updated_at=now(),updated_by=auth.uid() where id='main';
 update public.clock_state set level=0,remaining_seconds=v_seconds,level_seconds=v_seconds,
 running=true,started_at=clock_timestamp(),updated_at=clock_timestamp(),updated_by=auth.uid() where id='main';
 insert into public.audit_logs(user_id,action,entity_type,entity_id,details)
 values(auth.uid(),'start_friendly','friendly',p_id::text,jsonb_build_object('players',jsonb_array_length(v.participants)));
 return jsonb_build_object('ok',true,'duration',v_seconds,'players',jsonb_array_length(v.participants));
end;$function$


CREATE OR REPLACE FUNCTION public.plp_guard_closed_season()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
 if exists (select 1 from public.plp_seasons where season=new.season and status='closed') then
    raise exception 'Temporada % encerrada. Reabra na administracao antes de criar etapas.',new.season;
 end if;
 return new;
end;$function$


drop trigger if exists plp_stages_block_closed_season on public.stages;
create trigger plp_stages_block_closed_season before insert on public.stages for each row
 execute function public.plp_guard_closed_season();
do $grants$
declare f regprocedure;
begin
 for f in select unnest(array[
 'public.plp_admin_create_expense(text,numeric,integer,date,text)'::regprocedure,
 'public.plp_admin_set_expense_paid(uuid,date)'::regprocedure,
 'public.plp_admin_set_season_status(integer,boolean,text,text)'::regprocedure,
 'public.plp_admin_create_friendly(text,date,text,jsonb)'::regprocedure,
 'public.plp_admin_start_friendly(uuid)'::regprocedure,
 'public.plp_admin_finish_friendly(uuid,text)'::regprocedure
 ]) loop
  execute format('revoke all on function %s from public,anon',f);
  execute format('grant execute on function %s to authenticated',f);
 end loop;
end $grants$;
revoke all on function public.plp_guard_closed_season() from public,anon,authenticated;
notify pgrst,'reload schema';
