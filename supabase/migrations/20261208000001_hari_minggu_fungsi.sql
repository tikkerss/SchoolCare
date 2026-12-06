-- =====================================================================
-- SchoolCare · Hari Minggu bisa dipakai untuk jadwal pelajaran (2/2)
--
-- Jalankan SETELAH 20261208000000_hari_minggu.sql.
-- =====================================================================

-- Nama hari dari tanggal; sebelumnya hari Minggu menghasilkan null.
create or replace function public.nama_hari(p_tanggal date)
 returns hari_type
 language sql
 immutable
as $function$
  select ((array['senin','selasa','rabu','kamis','jumat','sabtu','minggu'])
          [extract(isodow from p_tanggal)::int])::public.hari_type
$function$;

-- Pengajuan izin/sakit orang tua: hari Minggu tetap dilewati, KECUALI kelas
-- siswa itu punya jadwal pelajaran di hari Minggu.
create or replace function public.terapkan_pengajuan_izin()
 returns trigger
 language plpgsql
 security definer
 set search_path to 'public'
as $function$
declare
  v_kelas  uuid;
  v_minggu boolean;
begin
  select kelas_id into v_kelas from public.siswa where id = new.siswa_id;
  if v_kelas is null then
    raise exception 'Siswa belum terdaftar di kelas mana pun';
  end if;

  select exists (select 1 from public.jadwal_pelajaran
                 where kelas_id = v_kelas and hari::text = 'minggu')
    into v_minggu;

  insert into public.absensi_siswa (siswa_id, kelas_id, tanggal, status, keterangan, pengajuan_izin_id)
  select new.siswa_id, v_kelas, d::date,
         new.jenis::text::public.status_kehadiran_siswa,
         'Diajukan orang tua: ' || new.alasan,
         new.id
  from generate_series(new.tanggal_mulai::timestamp, new.tanggal_selesai::timestamp, interval '1 day') d
  where extract(isodow from d) < 7 or v_minggu
  on conflict (siswa_id, tanggal) do update
    set status            = excluded.status,
        keterangan        = excluded.keterangan,
        pengajuan_izin_id = excluded.pengajuan_izin_id;
  return new;
end $function$;
