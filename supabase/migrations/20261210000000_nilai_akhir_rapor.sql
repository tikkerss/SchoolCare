-- =====================================================================
-- SchoolCare · Nilai final per mapel + rekap kehadiran di rapor
--
-- 1. Tabel nilai_akhir: guru mapel memasukkan NILAI FINAL per siswa per mapel
--    per semester (bobot dihitung di luar aplikasi). Wali kelas memakai nilai ini
--    sebagai nilai rapor (disalin ke rapor_nilai saat menyusun rapor).
--    Dibuat terpisah karena rapor_nilai hanya boleh diisi wali kelas.
-- 2. Kolom rekap kehadiran di tabel rapor (hadir, izin/sakit, alpa), disimpan
--    wali kelas saat menyusun rapor supaya angka di rapor tidak berubah lagi.
--
-- Dipakai: lib/features/guru/data/rekap_nilai_repository.dart
--          lib/features/wali_kelas/data/supabase_wali_kelas_repository.dart
-- Jalankan sekali di SQL Editor Supabase. Aman dijalankan ulang.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. nilai_akhir
-- ---------------------------------------------------------------------
create table if not exists public.nilai_akhir (
  id              uuid default gen_random_uuid() not null,
  siswa_id        uuid not null,
  mapel_id        uuid not null,
  tahun_ajaran_id uuid not null,
  semester        semester_type not null,
  nilai           numeric(5,2) not null,
  guru_id         uuid default auth.uid(),          -- guru yang terakhir mengisi
  created_at      timestamp with time zone default now() not null,
  updated_at      timestamp with time zone default now() not null,
  constraint nilai_akhir_pkey primary key (id),
  constraint nilai_akhir_nilai_check check (nilai >= 0 and nilai <= 100),
  constraint nilai_akhir_unik unique (siswa_id, mapel_id, tahun_ajaran_id, semester),
  constraint nilai_akhir_siswa_id_fkey foreign key (siswa_id) references public.siswa(id) on delete cascade,
  constraint nilai_akhir_mapel_id_fkey foreign key (mapel_id) references public.mata_pelajaran(id) on delete restrict,
  constraint nilai_akhir_tahun_ajaran_id_fkey foreign key (tahun_ajaran_id) references public.tahun_ajaran(id) on delete restrict,
  constraint nilai_akhir_guru_id_fkey foreign key (guru_id) references public.profiles(id) on delete set null
);

create index if not exists idx_nilai_akhir_siswa on public.nilai_akhir using btree (siswa_id, tahun_ajaran_id, semester);

drop trigger if exists trg_nilai_akhir_updated_at on public.nilai_akhir;
create trigger trg_nilai_akhir_updated_at before update on public.nilai_akhir
  for each row execute function set_updated_at();

alter table public.nilai_akhir enable row level security;

-- Baca: pihak sekolah, guru yang mengajar mapel itu di kelas siswa, dan wali kelas siswa.
-- (Orang tua melihat nilai lewat rapor yang sudah terbit, bukan dari tabel ini.)
drop policy if exists nilai_akhir_select on public.nilai_akhir;
create policy nilai_akhir_select on public.nilai_akhir as permissive for select to authenticated
  using (is_manajemen()
         or mengajar_mapel(kelas_siswa(siswa_id), mapel_id)
         or is_wali_kelas(kelas_siswa(siswa_id)));

-- Tulis: hanya guru yang mengajar mapel itu di kelas siswa.
drop policy if exists nilai_akhir_insert on public.nilai_akhir;
create policy nilai_akhir_insert on public.nilai_akhir as permissive for insert to authenticated
  with check (guru_id = auth.uid() and mengajar_mapel(kelas_siswa(siswa_id), mapel_id));

drop policy if exists nilai_akhir_update on public.nilai_akhir;
create policy nilai_akhir_update on public.nilai_akhir as permissive for update to authenticated
  using (mengajar_mapel(kelas_siswa(siswa_id), mapel_id))
  with check (guru_id = auth.uid() and mengajar_mapel(kelas_siswa(siswa_id), mapel_id));

drop policy if exists nilai_akhir_delete on public.nilai_akhir;
create policy nilai_akhir_delete on public.nilai_akhir as permissive for delete to authenticated
  using (mengajar_mapel(kelas_siswa(siswa_id), mapel_id));

drop policy if exists nilai_akhir_manajemen on public.nilai_akhir;
create policy nilai_akhir_manajemen on public.nilai_akhir as permissive for all to authenticated
  using (is_manajemen())
  with check (is_manajemen());


-- ---------------------------------------------------------------------
-- 2. Rekap kehadiran di rapor (dari absensi pagi wali kelas, satu semester)
--    hadir = hadir + terlambat, izin_sakit = izin + sakit, alpa = alpa
-- ---------------------------------------------------------------------
alter table public.rapor add column if not exists jumlah_hadir      integer;
alter table public.rapor add column if not exists jumlah_izin_sakit integer;
alter table public.rapor add column if not exists jumlah_alpa       integer;
