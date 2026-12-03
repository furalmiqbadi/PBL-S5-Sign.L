-- Pelajaran (`isi_materi`) harus terbaca oleh semua pengguna yang login.
--
-- Gejala: admin melihat 5 submateri Abjad (A-E, F-J, K-O, P-T, U-Z) beserta
-- pelajarannya, tetapi pengguna hanya menerima sebagian baris `isi_materi`
-- (mis. hanya A-E dan Angka). Akibatnya submateri F-J sampai U-Z tidak pernah
-- tampil di aplikasi karena dianggap kosong.
--
-- Policy di bawah bersifat permissive: hanya menambah izin baca untuk materi
-- yang sudah terbit, tanpa menghapus policy lain yang sudah ada.

alter table public.isi_materi enable row level security;
alter table public.bab_materi enable row level security;

drop policy if exists "isi_materi_select_published" on public.isi_materi;
create policy "isi_materi_select_published"
  on public.isi_materi for select to authenticated
  using (
    exists (
      select 1
      from public.materi m
      where m.id = isi_materi.materi_id
        and m.is_published
    )
  );

drop policy if exists "bab_materi_select_published" on public.bab_materi;
create policy "bab_materi_select_published"
  on public.bab_materi for select to authenticated
  using (
    exists (
      select 1
      from public.materi m
      where m.id = bab_materi.materi_id
        and m.is_published
    )
  );

grant select on public.isi_materi, public.bab_materi to authenticated;
