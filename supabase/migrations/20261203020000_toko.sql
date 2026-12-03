-- Toko Sign.L: beli item dengan poin (freeze streak, pulihkan streak, buka materi).

alter table public.profiles
  add column if not exists streak_freeze integer not null default 0,
  add column if not exists streak_tertinggi integer not null default 0,
  add column if not exists buka_materi integer not null default 0;

-- Simpan rekor streak supaya "Pulihkan Streak" punya angka tujuan.
create or replace function public.simpan_streak_tertinggi()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.streak_tertinggi := greatest(
    coalesce(new.streak_tertinggi, 0),
    coalesce(new.streak, 0)
  );
  return new;
end;
$$;

drop trigger if exists profiles_streak_tertinggi on public.profiles;
create trigger profiles_streak_tertinggi
  before insert or update of streak on public.profiles
  for each row execute function public.simpan_streak_tertinggi();

-- Katalog item toko.
create table if not exists public.toko_item (
  kode text primary key,
  nama text not null,
  deskripsi text not null default '',
  harga integer not null check (harga >= 0),
  ikon text not null default 'storefront',
  kategori text not null default 'Lainnya',
  jumlah integer not null default 1 check (jumlah > 0),
  urutan integer not null default 0,
  aktif boolean not null default true
);

-- Untuk basis data yang sudah punya tabel versi awal.
alter table public.toko_item
  add column if not exists kategori text not null default 'Lainnya',
  add column if not exists jumlah integer not null default 1;

insert into public.toko_item
  (kode, nama, deskripsi, harga, ikon, kategori, jumlah, urutan)
values
  ('freeze_streak', 'Bekukan Streak',
   'Simpan streak sekali saat kamu absen sehari.', 50, 'ac_unit',
   'Streak', 1, 1),
  ('freeze_streak_3', 'Paket Bekukan ×3',
   'Tiga pelindung streak sekaligus, hemat 30 poin.', 120, 'ac_unit',
   'Streak', 3, 2),
  ('pulihkan_streak', 'Pulihkan Streak',
   'Kembalikan streak ke rekor tertinggi yang pernah kamu capai.', 80,
   'restore', 'Streak', 1, 3),
  ('buka_materi', 'Buka Materi Terkunci',
   'Lewati satu prasyarat dan mulai bab yang masih terkunci.', 120,
   'lock_open', 'Materi', 1, 4),
  ('buka_materi_3', 'Paket Buka ×3',
   'Tiga kunci materi sekaligus, hemat 60 poin.', 300, 'lock_open',
   'Materi', 3, 5)
on conflict (kode) do update set
  nama = excluded.nama,
  deskripsi = excluded.deskripsi,
  harga = excluded.harga,
  ikon = excluded.ikon,
  kategori = excluded.kategori,
  jumlah = excluded.jumlah,
  urutan = excluded.urutan;

-- Riwayat pembelian.
create table if not exists public.pembelian_toko (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  item_kode text not null references public.toko_item (kode),
  harga integer not null,
  dibuat_pada timestamptz not null default now()
);

create index if not exists pembelian_toko_user_idx
  on public.pembelian_toko (user_id, dibuat_pada desc);

alter table public.pembelian_toko enable row level security;

drop policy if exists "pembelian_select_self" on public.pembelian_toko;
create policy "pembelian_select_self"
  on public.pembelian_toko for select to authenticated
  using (user_id = (select auth.uid()));

grant select on public.pembelian_toko to authenticated;
grant select on public.toko_item to authenticated;

-- Beli item: potong poin, terapkan efek, catat riwayat. Mengembalikan sisa poin.
create or replace function public.beli_toko(p_kode text)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := (select auth.uid());
  v_harga integer;
  v_jumlah integer;
  v_saldo integer;
  v_sisa integer;
begin
  if v_user is null then
    raise exception 'Kamu harus masuk dulu.';
  end if;

  select harga, jumlah into v_harga, v_jumlah
  from public.toko_item
  where kode = p_kode and aktif;

  if v_harga is null then
    raise exception 'Item tidak tersedia.';
  end if;

  select points into v_saldo
  from public.profiles
  where id = v_user
  for update;

  if v_saldo is null then
    raise exception 'Profil tidak ditemukan.';
  end if;
  if v_saldo < v_harga then
    raise exception 'Poin kamu belum cukup.';
  end if;

  update public.profiles
     set points = points - v_harga,
         streak_freeze = streak_freeze
           + case when p_kode like 'freeze_streak%' then v_jumlah else 0 end,
         buka_materi = buka_materi
           + case when p_kode like 'buka_materi%' then v_jumlah else 0 end,
         streak = case
           when p_kode = 'pulihkan_streak'
             then greatest(streak, streak_tertinggi)
           else streak
         end
   where id = v_user;

  insert into public.pembelian_toko (user_id, item_kode, harga)
  values (v_user, p_kode, v_harga);

  select points into v_sisa from public.profiles where id = v_user;
  return v_sisa;
end;
$$;

grant execute on function public.beli_toko(text) to authenticated;
revoke all on function public.beli_toko(text) from public, anon;
