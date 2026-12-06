import 'dart:typed_data';

import 'models.dart';
import 'rapor_models.dart';

abstract class RaporRepository {
  Future<Kelas?> getKelasWali();
  Future<String> getSemesterAktif();
  Future<List<RaporRingkas>> getDaftarRapor(String kelasId);
  Future<RaporDetail> getRapor(String siswaId);
  Future<void> simpanDraft(RaporDetail rapor);

  /// Upload PDF ke Storage, mengembalikan path yang disimpan di kolom file.
  Future<String> uploadPdf(String siswaId, String namaFile, Uint8List isiFile);
  Future<void> terbitkan(String siswaId);
  Future<void> konfirmasiPengambilan(String siswaId);
}
