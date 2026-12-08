-- Reduzir privilegios das novas tabelas: RLS nao protege TRUNCATE.
revoke all on public.plp_expenses, public.plp_expense_installments, public.plp_seasons, public.plp_friendlies
 from public, anon, authenticated;
grant select on public.plp_expenses, public.plp_expense_installments, public.plp_seasons, public.plp_friendlies
 to anon, authenticated;
grant insert,update on public.plp_expenses, public.plp_expense_installments, public.plp_friendlies
 to authenticated;
grant insert,update on public.plp_seasons to authenticated;
