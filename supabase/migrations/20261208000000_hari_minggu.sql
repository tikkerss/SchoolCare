-- =====================================================================
-- SchoolCare · Hari Minggu bisa dipakai untuk jadwal pelajaran (1/2)
--
-- Menambah nilai 'minggu' ke enum hari_type.
-- PENTING: jalankan file ini SENDIRIAN dulu (Run), baru file
-- 20261208000001_hari_minggu_fungsi.sql. PostgreSQL tidak mengizinkan nilai
-- enum baru dipakai di transaksi yang sama dengan saat nilai itu ditambahkan.
-- =====================================================================

alter type public.hari_type add value if not exists 'minggu' after 'sabtu';
