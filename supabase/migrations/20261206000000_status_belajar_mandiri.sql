-- =====================================================================
-- SchoolCare · Status kelas "belajar_mandiri"
--
-- Guru yang tidak hadir dan tidak ada guru pengganti kini memilih
-- "belajar mandiri": siswa mengerjakan instruksi dari guru, yang disimpan
-- di kolom absensi_guru.berita_acara (ikut tampil di aplikasi orang tua).
--
-- Constraint chk_status_absensi_guru tidak perlu diubah: belajar_mandiri
-- termasuk "tidak hadir, status kelas bukan berlangsung, tanpa pengganti".
--
-- Dipakai: lib/features/guru/data/guru_repository.dart (absenTidakHadir)
-- Jalankan sekali di SQL Editor Supabase.
-- =====================================================================

alter type public.status_kelas add value if not exists 'belajar_mandiri' after 'digantikan';
