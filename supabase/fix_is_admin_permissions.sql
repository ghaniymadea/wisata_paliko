-- RLS policies call this helper while evaluating public and authenticated reads.
grant execute on function public.is_admin() to anon, authenticated;
