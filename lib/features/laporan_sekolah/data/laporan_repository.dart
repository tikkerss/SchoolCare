import 'laporan_models.dart';

/// Kontrak data laporan Pihak Sekolah.
/// Implementasinya: SupabaseLaporanRepository (supabase_laporan_repository.dart).
abstract class LaporanRepository {
  Future<List<AbsensiGuruItem>> getAbsensiGuruHarian(DateTime tanggal);
  Future<List<RekapGuru>> getRekapGuruBulanan(DateTime bulan);
  Future<List<RekapKelas>> getRekapKehadiranKelas(DateTime bulan);
  Future<List<RaporKelas>> getStatusRapor();
}
