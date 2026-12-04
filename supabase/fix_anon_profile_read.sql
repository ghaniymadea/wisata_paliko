create or replace view public.public_profiles
with (security_barrier = true)
as
select id, username, nama, foto_profil
from public.users;

revoke all on public.public_profiles from public, anon, authenticated;
grant select on public.public_profiles to anon, authenticated;

notify pgrst, 'reload schema';
