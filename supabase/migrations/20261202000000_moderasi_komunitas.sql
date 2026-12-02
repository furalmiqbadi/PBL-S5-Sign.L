-- Moderasi komunitas: soft delete, sematkan komentar, blokir pengguna,
-- dan laporan yang menunjuk konten aslinya.
-- Idempoten: aman dijalankan berulang.

-- 1. Soft delete + sematkan komentar ---------------------------------------
alter table public.posts
  add column if not exists dihapus_pada timestamptz;

alter table public.post_comments
  add column if not exists dihapus_pada timestamptz,
  add column if not exists disematkan boolean not null default false;

-- 2. Blokir / suspend pengguna ---------------------------------------------
alter table public.profiles
  add column if not exists diblokir_sampai timestamptz,
  add column if not exists alasan_blokir text,
  add column if not exists blokir_permanen boolean not null default false;

-- 3. Laporan menunjuk konten aslinya ---------------------------------------
alter table public.laporan
  add column if not exists target_id uuid,
  add column if not exists target_tipe text,
  add column if not exists terlapor_id uuid,
  add column if not exists alasan_kode text,
  add column if not exists ditangani_oleh uuid,
  add column if not exists ditutup_pada timestamptz;

-- Cegah laporan ganda dari pelapor yang sama untuk konten yang sama.
create unique index if not exists laporan_unik_pelapor_target
  on public.laporan (target_id, lower(pelapor))
  where status = 'baru' and target_id is not null;

create index if not exists laporan_status_idx
  on public.laporan (status, created_at desc);

-- 4. Bantuan cek admin ------------------------------------------------------
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin'
  );
$$;

-- 5. Kebijakan admin untuk moderasi ----------------------------------------
drop policy if exists "admin update posts" on public.posts;
create policy "admin update posts" on public.posts
  for update to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists "admin update post_comments" on public.post_comments;
create policy "admin update post_comments" on public.post_comments
  for update to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists "admin update laporan" on public.laporan;
create policy "admin update laporan" on public.laporan
  for update to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists "admin update profiles" on public.profiles;
create policy "admin update profiles" on public.profiles
  for update to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- 6. Cegah pengguna yang diblokir menulis --------------------------------
create or replace function public.sedang_diblokir(uid uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = uid
      and (blokir_permanen or (diblokir_sampai is not null and diblokir_sampai > now()))
  );
$$;

drop policy if exists "blokir insert posts" on public.posts;
create policy "blokir insert posts" on public.posts
  as restrictive for insert to authenticated
  with check (not public.sedang_diblokir(auth.uid()));

drop policy if exists "blokir insert post_comments" on public.post_comments;
create policy "blokir insert post_comments" on public.post_comments
  as restrictive for insert to authenticated
  with check (not public.sedang_diblokir(auth.uid()));

-- 7. Penulis postingan boleh menyematkan komentar di postingannya --------
drop policy if exists "penulis sematkan komentar" on public.post_comments;
create policy "penulis sematkan komentar" on public.post_comments
  for update to authenticated
  using (
    exists (
      select 1 from public.posts p
      where p.id = post_comments.post_id and p.user_id = auth.uid()
    )
  )
  with check (
    exists (
      select 1 from public.posts p
      where p.id = post_comments.post_id and p.user_id = auth.uid()
    )
  );
