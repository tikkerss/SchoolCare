import 'package:schoolcare/features/guru/models/tugas.dart';

/// Satu nilai tugas/ulangan milik siswa (acuan, dari tabel `nilai`).
class NilaiRingkas {
  final String jenis, judul;
  final double nilai;

  const NilaiRingkas({required this.jenis, required this.judul, required this.nilai});
}

/// Rekap satu siswa untuk satu mapel pada semester aktif:
/// semua nilai tugas/ulangan (acuan) + nilai final yang diisi guru (tabel `nilai_akhir`).
class RekapSiswa {
  final String siswaId, nama, nis;
  final List<NilaiRingkas> nilai;
  final String? nilaiAkhirId; // null = nilai final belum diisi
  final double? nilaiAkhir;

  const RekapSiswa({
    required this.siswaId,
    required this.nama,
    required this.nis,
    this.nilai = const [],
    this.nilaiAkhirId,
    this.nilaiAkhir,
  });

  /// Rata-rata nilai satu jenis (null kalau belum ada nilainya).
  double? rataRata(String jenis) {
    final list = [for (final n in nilai) if (n.jenis == jenis) n.nilai];
    if (list.isEmpty) return null;
    return list.reduce((a, b) => a + b) / list.length;
  }

  int jumlah(String jenis) => nilai.where((n) => n.jenis == jenis).length;

  /// Contoh: "Tugas 85 (3) · UH 80 (2) · UTS 78 · UAS –"
  String get ringkasan {
    String bagian(String jenis, String label) {
      final r = rataRata(jenis);
      if (r == null) return '$label –';
      final n = jumlah(jenis);
      final angka = r == r.roundToDouble() ? r.toInt().toString() : r.toStringAsFixed(1);
      return n > 1 ? '$label $angka ($n)' : '$label $angka';
    }

    return [
      bagian(JenisPenilaian.tugas, 'Tugas'),
      bagian(JenisPenilaian.ulanganHarian, 'UH'),
      bagian(JenisPenilaian.uts, 'UTS'),
      bagian(JenisPenilaian.uas, 'UAS'),
    ].join(' · ');
  }
}

/// Hasil rekap satu kelas + mapel.
class RekapNilai {
  final List<RekapSiswa> siswa;

  /// false kalau tabel nilai_akhir belum dibuat Backend (nilai final belum bisa disimpan).
  final bool nilaiAkhirAktif;

  const RekapNilai(this.siswa, {required this.nilaiAkhirAktif});

  int get terisi => siswa.where((s) => s.nilaiAkhir != null).length;
}
