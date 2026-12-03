-- Perbaikan RLS hasil_kuis: pengguna hanya dapat membaca dan menyimpan
-- hasilnya sendiri. Aman dijalankan ulang; dilewati bila tabel belum ada.
-- Jalankan setelah 20261115000003_username_immutable.sql.

do $$
declare
  pol record;
begin
  if to_regclass('public.hasil_kuis') is null then
    raise notice 'public.hasil_kuis belum ada; policy dilewati.';
    return;
  end if;

  alter table public.hasil_kuis enable row level security;

  -- Hapus kebijakan INSERT lama yang mungkin memiliki WITH CHECK keliru.
  for pol in
    select policyname
    from pg_policies
    where schemaname = 'public'
      and tablename = 'hasil_kuis'
      and cmd = 'INSERT'
  loop
    execute format('drop policy if exists %I on public.hasil_kuis', pol.policyname);
  end loop;
end $$;

do $$
declare
  syarat text;
begin
  if to_regclass('public.hasil_kuis') is null then
    raise notice 'public.hasil_kuis belum ada; policy dilewati.';
    return;
  end if;

  if exists (
    select 1
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'hasil_kuis'
      and column_name = 'user_id'
      and data_type = 'uuid'
  ) then
    syarat := 'user_id = (select auth.uid())';
  else
    syarat := 'user_id = (select auth.uid())::text';
  end if;

  drop policy if exists "hasil_kuis_select_own" on public.hasil_kuis;
  drop policy if exists "hasil_kuis_insert_own" on public.hasil_kuis;

  execute format(
    'create policy "hasil_kuis_select_own" on public.hasil_kuis '
    'for select to authenticated using (%s)',
    syarat
  );
  execute format(
    'create policy "hasil_kuis_insert_own" on public.hasil_kuis '
    'for insert to authenticated with check (%s)',
    syarat
  );

  revoke all on public.hasil_kuis from public, anon, authenticated;
  grant select, insert on public.hasil_kuis to authenticated;
end $$;
