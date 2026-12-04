alter table public.media_spot
  add column if not exists urutan integer not null default 0;

do $$
begin
  if not exists (
    select 1
    from pg_catalog.pg_constraint
    where conrelid = 'public.media_spot'::regclass
      and conname = 'media_spot_urutan_nonnegative'
  ) then
    alter table public.media_spot
      add constraint media_spot_urutan_nonnegative check (urutan >= 0);
  end if;
end;
$$;

create or replace function public.enforce_spot_media_limit()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_count integer;
begin
  if tg_op = 'UPDATE' and new.id_spot = old.id_spot then
    return new;
  end if;

  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(new.id_spot::text, 0)
  );
  select count(*) into v_count
  from public.media_spot media
  where media.id_spot = new.id_spot
    and media.id is distinct from new.id;

  if v_count >= 10 then
    raise exception 'Maksimal 10 foto atau video per postingan.'
      using errcode = '23514';
  end if;
  return new;
end;
$$;

revoke all on function public.enforce_spot_media_limit()
  from public, anon, authenticated;
drop trigger if exists media_spot_limit_insert on public.media_spot;
create trigger media_spot_limit_insert
before insert on public.media_spot
for each row execute function public.enforce_spot_media_limit();
drop trigger if exists media_spot_limit_update on public.media_spot;
create trigger media_spot_limit_update
before update of id_spot on public.media_spot
for each row execute function public.enforce_spot_media_limit();

create index if not exists media_spot_order_idx
  on public.media_spot (id_spot, urutan);
