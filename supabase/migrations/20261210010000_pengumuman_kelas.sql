-- =====================================================================
-- SchoolCare · Pengumuman kelas dari guru mapel
--
-- Berbeda dengan tabel pengumuman (pengumuman sekolah, hanya Pihak Sekolah),
-- tabel ini untuk pengumuman guru ke SATU kelas, mis. "Besok bawa baju putih".
-- Tidak dinilai. Tanggal "diperlukan pada" boleh kosong.
--
-- Dipakai: lib/features/guru/data/tugas_repository.dart (tab Tugas → Pengumuman)
-- Untuk tampilan Orang Tua: baca tabel ini dengan filter kelas_id anak.
-- Jalankan sekali di SQL Editor Supabase. Aman dijalankan ulang.
-- =====================================================================

create table if not exists public.pengumuman_kelas (
  id              uuid default gen_random_uuid() not null,
  kelas_id        uuid not null,
  mapel_id        uuid not null,
  guru_id         uuid default auth.uid() not null,
  judul           text not null,
  isi             text not null,
  diperlukan_pada date,                       -- opsional: barang/kegiatan diperlukan kapan
  created_at      timestamp with time zone default now() not null,
  updated_at      timestamp with time zone default now() not null,
  constraint pengumuman_kelas_pkey primary key (id),
  constraint pengumuman_kelas_kelas_id_fkey foreign key (kelas_id) references public.kelas(id) on delete cascade,
  constraint pengumuman_kelas_mapel_id_fkey foreign key (mapel_id) references public.mata_pelajaran(id) on delete restrict,
  constraint pengumuman_kelas_guru_id_fkey foreign key (guru_id) references public.profiles(id) on delete cascade
);

create index if not exists idx_pengumuman_kelas_kelas on public.pengumuman_kelas using btree (kelas_id, created_at desc);

drop trigger if exists trg_pengumuman_kelas_updated_at on public.pengumuman_kelas;
create trigger trg_pengumuman_kelas_updated_at before update on public.pengumuman_kelas
  for each row execute function set_updated_at();

alter table public.pengumuman_kelas enable row level security;

-- Baca: pihak sekolah, semua guru, dan orang tua yang anaknya di kelas itu (sama seperti tabel tugas).
drop policy if exists pengumuman_kelas_select on public.pengumuman_kelas;
create policy pengumuman_kelas_select on public.pengumuman_kelas as permissive for select to authenticated
  using (is_manajemen() or is_guru() or ortu_di_kelas(kelas_id));

-- Tulis: guru yang mengajar mapel itu di kelas itu; ubah/hapus hanya miliknya sendiri.
drop policy if exists pengumuman_kelas_insert on public.pengumuman_kelas;
create policy pengumuman_kelas_insert on public.pengumuman_kelas as permissive for insert to authenticated
  with check (guru_id = auth.uid() and mengajar_mapel(kelas_id, mapel_id));

drop policy if exists pengumuman_kelas_update on public.pengumuman_kelas;
create policy pengumuman_kelas_update on public.pengumuman_kelas as permissive for update to authenticated
  using (guru_id = auth.uid() and is_guru())
  with check (guru_id = auth.uid() and mengajar_mapel(kelas_id, mapel_id));

drop policy if exists pengumuman_kelas_delete on public.pengumuman_kelas;
create policy pengumuman_kelas_delete on public.pengumuman_kelas as permissive for delete to authenticated
  using (guru_id = auth.uid() and is_guru());

drop policy if exists pengumuman_kelas_manajemen on public.pengumuman_kelas;
create policy pengumuman_kelas_manajemen on public.pengumuman_kelas as permissive for all to authenticated
  using (is_manajemen())
  with check (is_manajemen());

do $$
begin
  alter publication supabase_realtime add table public.pengumuman_kelas;
exception when duplicate_object then null;
end $$;
