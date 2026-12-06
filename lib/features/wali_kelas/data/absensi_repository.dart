import 'models.dart';

/// Kontrak akses data absensi Wali Kelas.
/// Implementasinya: SupabaseAbsensiRepository (supabase_wali_kelas_repository.dart).
abstract class AbsensiRepository {
  // --- Absensi pagi ---
  Future<Kelas?> getKelasWali();
  Future<List<BarisAbsensi>> getAbsensiHarian(String kelasId, DateTime tanggal);
  Future<void> simpanAbsensi(DateTime tanggal, List<BarisAbsensi> baris);

  // --- Rekap & riwayat ---
  Future<List<RekapSiswa>> getRekapBulanan(String kelasId, DateTime bulan);
  Future<List<AbsensiHarian>> getAbsensiSiswa(String siswaId, DateTime bulan);
  Future<List<RiwayatPerubahan>> getRiwayatPerubahan(String siswaId, DateTime bulan);

  // --- Catatan guru mapel (dari absensi per jam, tabel absensi_mapel) ---
  Future<List<CatatanGuru>> getCatatanGuru(String siswaId, DateTime bulan);
}
