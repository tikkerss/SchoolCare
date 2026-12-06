/// Satu siswa di kelas yang sedang diajar, pada jam pelajaran ini:
/// status absensi pagi (dari wali kelas) dan status absensi jam ini (dari guru mapel).
class SiswaKelas {
  final String id, nama, nis;

  /// Absensi pagi wali kelas (absensi_siswa.status). null = belum diabsen wali kelas.
  final String? statusPagi, keteranganPagi;

  /// Absensi jam pelajaran ini (absensi_mapel.status). null = guru belum mengabsen jam ini.
  final String? statusJam, keteranganJam;

  const SiswaKelas({
    required this.id,
    required this.nama,
    required this.nis,
    this.statusPagi,
    this.keteranganPagi,
    this.statusJam,
    this.keteranganJam,
  });

  /// Status yang dipilih otomatis sebelum guru mengubahnya:
  /// hasil absensi jam ini kalau sudah ada; kalau belum, ikut absensi pagi
  /// bila siswa tidak masuk sejak pagi (izin/sakit/alpa); selain itu hadir.
  String get statusAwal {
    if (statusJam != null) return statusJam!;
    const tidakMasuk = {'izin', 'sakit', 'alpa'};
    return tidakMasuk.contains(statusPagi) ? statusPagi! : 'hadir';
  }
}

/// Daftar siswa satu kelas untuk satu jam pelajaran.
class DaftarSiswa {
  final List<SiswaKelas> siswa;

  const DaftarSiswa(this.siswa);

  /// true kalau absensi jam ini sudah pernah disimpan.
  bool get sudahDiabsen => siswa.any((s) => s.statusJam != null);
}
