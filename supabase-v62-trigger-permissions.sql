alter function public.plp_v62_shorten_clock_to_final_table() security definer;
alter function public.plp_v62_on_elimination_shorten_clock() security definer;
alter function public.plp_v62_clock_start_speed() security definer;
-- Triggers executam estas rotinas com suas permissoes internas; publico e usuarios nao as chamam diretamente.
revoke all on function public.plp_v62_shorten_clock_to_final_table() from public,anon,authenticated;
revoke all on function public.plp_v62_on_elimination_shorten_clock() from public,anon,authenticated;
revoke all on function public.plp_v62_clock_start_speed() from public,anon,authenticated;