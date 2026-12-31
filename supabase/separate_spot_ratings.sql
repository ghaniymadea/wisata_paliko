-- Run after schema.sql to separate spot ratings from tips/comments.

create table if not exists public.spot_ratings (
  id_spot uuid not null references public.spots(id) on delete cascade,
  id_user uuid not null references public.users(id) on delete cascade,
  rating_bintang smallint not null check (rating_bintang between 1 and 5),
  created_at timestamptz not null default now(),
  primary key (id_spot, id_user)
);

alter table public.spot_ratings enable row level security;

do $$
begin
  if exists (
    select 1
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'tips_warga'
      and column_name = 'rating_bintang'
  ) then
    execute $migration$
      insert into public.spot_ratings (id_spot, id_user, rating_bintang)
      select id_spot, id_penulis, round(avg(rating_bintang))::smallint
      from public.tips_warga
      where rating_bintang is not null
      group by id_spot, id_penulis
      on conflict (id_spot, id_user) do nothing
    $migration$;

    alter table public.tips_warga drop column rating_bintang;
  end if;
end;
$$;

drop policy if exists spot_ratings_owner_read on public.spot_ratings;
create policy spot_ratings_owner_read on public.spot_ratings
for select to authenticated using (id_user = auth.uid());

drop policy if exists spot_ratings_owner_insert on public.spot_ratings;
create policy spot_ratings_owner_insert on public.spot_ratings
for insert to authenticated
with check (
  id_user = auth.uid()
  and exists (
    select 1 from public.spots s
    where s.id = id_spot and s.id_status_verifikasi = 2
  )
);

drop policy if exists spot_ratings_owner_update on public.spot_ratings;
create policy spot_ratings_owner_update on public.spot_ratings
for update to authenticated
using (id_user = auth.uid())
with check (
  id_user = auth.uid()
  and exists (
    select 1 from public.spots s
    where s.id = id_spot and s.id_status_verifikasi = 2
  )
);

create or replace function public.get_spot_rating_summary(p_id_spot uuid)
returns table (
  average_rating numeric,
  rating_count bigint,
  my_rating smallint
)
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select
    coalesce(avg(r.rating_bintang), 0)::numeric(3, 2),
    count(*)::bigint,
    (
      select mine.rating_bintang
      from public.spot_ratings mine
      where mine.id_spot = p_id_spot
        and mine.id_user = (select auth.uid())
      limit 1
    )
  from public.spot_ratings r
  where r.id_spot = p_id_spot;
$$;

revoke all on function public.get_spot_rating_summary(uuid) from public;
grant select, insert, update on public.spot_ratings to authenticated;
grant execute on function public.get_spot_rating_summary(uuid)
  to anon, authenticated;

notify pgrst, 'reload schema';
