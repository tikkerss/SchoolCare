-- =====================================================================
-- SchoolCare · Absensi siswa per jam pelajaran (absensi_mapel)
--
-- Wali kelas tetap mengisi absensi pagi (absensi_siswa, satu baris per hari).
-- Selain itu, setiap guru mapel mengabsen siswa pada jam pelajarannya sendiri,
-- jadi siswa yang pagi hadir tetapi siang tidak masuk kelas tetap tercatat.
--
-- Menggantikan fitur catatan_siswa (catatan kejadian kini ditulis sebagai
-- keterangan pada absensi per jam).
--
-- Dipakai: lib/features/guru/data/siswa_repository.dart
-- Jalankan sekali di SQL Editor Supabase.
-- =====================================================================

create table public.absensi_mapel (
  id uuid default gen_random_uuid() not null,
  jadwal_id uuid not null,                                -- jam pelajaran yang diabsen
  siswa_id uuid not null,
  tanggal date default tanggal_hari_ini() not null,
  status status_kehadiran_siswa not null,                 -- hadir, terlambat, izin, sakit, alpa
  keterangan text,                                        -- mis. "izin ke UKS", "dipanggil BK"
  dicatat_oleh uuid default auth.uid(),
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  constraint absensi_mapel_pkey primary key (id),
  constraint absensi_mapel_jadwal_siswa_tanggal_key unique (jadwal_id, siswa_id, tanggal),
  constraint absensi_mapel_jadwal_id_fkey foreign key (jadwal_id) references public.jadwal_pelajaran(id) on delete cascade,
  constraint absensi_mapel_siswa_id_fkey foreign key (siswa_id) references public.siswa(id) on delete cascade,
  constraint absensi_mapel_dicatat_oleh_fkey foreign key (dicatat_oleh) references public.profiles(id) on delete set null
);

create index idx_absensi_mapel_siswa_tanggal on public.absensi_mapel using btree (siswa_id, tanggal);

-- Guru boleh mengabsen siswa pada jam pelajaran miliknya, atau yang ia gantikan hari itu,
-- dan hanya siswa dari kelas jadwal tersebut.
create or replace function public.bisa_absen_mapel(p_jadwal_id uuid, p_siswa_id uuid, p_tanggal date)
 returns boolean
 language sql
 stable security definer
 set search_path to 'public'
as $function$
  select public.is_guru() and exists (
    select 1 from public.jadwal_pelajaran j
    where j.id = p_jadwal_id
      and j.kelas_id = public.kelas_siswa(p_siswa_id)
      and (j.guru_id = auth.uid()
           or exists (select 1 from public.absensi_guru ag
                      where ag.jadwal_id = j.id and ag.tanggal = p_tanggal
                        and ag.guru_pengganti_id = auth.uid())))
$function$;

-- Tanggal harus sesuai hari jadwalnya (fungsi yang sama dengan absensi guru).
create trigger trg_absensi_mapel_validasi before insert or update of jadwal_id, tanggal on public.absensi_mapel
  for each row execute function validasi_absensi_guru();
create trigger trg_absensi_mapel_updated_at before update on public.absensi_mapel
  for each row execute function set_updated_at();

alter table public.absensi_mapel enable row level security;

-- Baca: manajemen, guru di kelas siswa (termasuk wali kelas), orang tua siswa itu.
create policy absensi_mapel_select on public.absensi_mapel as permissive for select to authenticated
  using (is_manajemen() or guru_di_kelas(kelas_siswa(siswa_id)) or ortu_dari_siswa(siswa_id));

-- Isi: guru pemilik / pengganti jam pelajaran itu, hanya untuk hari ini.
create policy absensi_mapel_insert on public.absensi_mapel as permissive for insert to authenticated
  with check (tanggal = tanggal_hari_ini() and bisa_absen_mapel(jadwal_id, siswa_id, tanggal));

-- Ubah: sama, hanya pada hari yang sama.
create policy absensi_mapel_update on public.absensi_mapel as permissive for update to authenticated
  using (tanggal = tanggal_hari_ini() and bisa_absen_mapel(jadwal_id, siswa_id, tanggal))
  with check (tanggal = tanggal_hari_ini() and bisa_absen_mapel(jadwal_id, siswa_id, tanggal));

-- Manajemen boleh mengelola semuanya (koreksi data).
create policy absensi_mapel_manajemen on public.absensi_mapel as permissive for all to authenticated
  using (is_manajemen())
  with check (is_manajemen());

-- Orang tua dan wali kelas melihat perubahan langsung.
alter publication supabase_realtime add table public.absensi_mapel;

-- Fitur catatan_siswa diganti absensi per jam (keterangan di atas).
drop table if exists public.catatan_siswa;
