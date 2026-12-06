/// Kombinasi kelas + mapel yang diajar guru (dari jadwal), untuk pilihan saat membuat tugas.
class KelasMapel {
  final String kelasId, namaKelas, mapelId, mapel;

  const KelasMapel({required this.kelasId, required this.namaKelas, required this.mapelId, required this.mapel});

  String get kunci => '$kelasId|$mapelId';
  String get label => '$mapel • Kelas $namaKelas';
}

/// Jenis penilaian yang dibuat guru. Kodenya sama dengan enum `jenis_penilaian`
/// (tabel nilai) dan `jenis_ujian` (tabel ujian) di Supabase.
class JenisPenilaian {
  JenisPenilaian._();

  static const tugas = 'tugas';
  static const ulanganHarian = 'ulangan_harian';
  static const uts = 'uts';
  static const uas = 'uas';

  static const ulangan = [ulanganHarian, uts, uas];

  static String label(String jenis) => switch (jenis) {
        tugas => 'Tugas',
        ulanganHarian => 'Ulangan Harian',
        uts => 'UTS',
        uas => 'UAS',
        _ => jenis,
      };
}

/// Satu tugas (tabel `tugas`) atau ulangan (tabel `ujian`) buatan guru yang login.
class TugasGuru {
  final String id, judul, kelasId, namaKelas, mapelId, mapel;

  /// 'tugas' | 'ulangan_harian' | 'uts' | 'uas' (lihat [JenisPenilaian]).
  final String jenis;

  /// Tugas: petunjuk. Ulangan: materi.
  final String? deskripsi;

  /// Tugas: deadline (tanggal + jam). Ulangan: tanggal pelaksanaan (jam 00:00).
  final DateTime tenggat;

  /// Jumlah siswa yang sudah dinilai / jumlah siswa aktif di kelas.
  final int dinilai, jumlahSiswa;

  const TugasGuru({
    required this.id,
    required this.judul,
    required this.kelasId,
    required this.namaKelas,
    required this.mapelId,
    required this.mapel,
    required this.tenggat,
    this.jenis = JenisPenilaian.tugas,
    this.deskripsi,
    this.dinilai = 0,
    this.jumlahSiswa = 0,
  });

  /// Baris tabel `tugas`.
  factory TugasGuru.fromJson(Map<String, dynamic> j, {int dinilai = 0, int jumlahSiswa = 0}) => TugasGuru(
        id: j['id'] as String,
        judul: j['judul'] as String,
        deskripsi: j['deskripsi'] as String?,
        tenggat: DateTime.parse(j['tenggat'] as String).toLocal(),
        kelasId: j['kelas_id'] as String,
        namaKelas: j['kelas']['nama_kelas'] as String,
        mapelId: j['mapel_id'] as String,
        mapel: (j['mata_pelajaran']?['nama'] as String?) ?? '-',
        dinilai: dinilai,
        jumlahSiswa: jumlahSiswa,
      );

  /// Baris tabel `ujian`.
  factory TugasGuru.fromUjian(Map<String, dynamic> j, {int dinilai = 0, int jumlahSiswa = 0}) => TugasGuru(
        id: j['id'] as String,
        jenis: j['jenis'] as String,
        judul: j['judul'] as String,
        deskripsi: j['materi'] as String?,
        tenggat: DateTime.parse(j['tanggal'] as String), // 'yyyy-MM-dd' → tanggal lokal
        kelasId: j['kelas_id'] as String,
        namaKelas: j['kelas']['nama_kelas'] as String,
        mapelId: j['mapel_id'] as String,
        mapel: (j['mata_pelajaran']?['nama'] as String?) ?? '-',
        dinilai: dinilai,
        jumlahSiswa: jumlahSiswa,
      );

  bool get ulangan => jenis != JenisPenilaian.tugas;
  String get labelJenis => JenisPenilaian.label(jenis);

  /// Tabel sumber & kolom penghubung di tabel nilai.
  String get tabel => ulangan ? 'ujian' : 'tugas';
  String get kolomNilai => ulangan ? 'ujian_id' : 'tugas_id';

  /// Tugas: lewat deadline. Ulangan: tanggalnya sudah lewat (hari ini belum dianggap lewat).
  bool get lewat {
    final n = DateTime.now();
    return ulangan ? tenggat.isBefore(DateTime(n.year, n.month, n.day)) : tenggat.isBefore(n);
  }

  KelasMapel get kelasMapel => KelasMapel(kelasId: kelasId, namaKelas: namaKelas, mapelId: mapelId, mapel: mapel);
}

/// Nilai satu siswa untuk satu tugas/ulangan (baris tabel `nilai`).
class NilaiSiswa {
  final String siswaId, nama, nis;
  final String? nilaiId; // null = belum dinilai
  final double? nilai;

  const NilaiSiswa({required this.siswaId, required this.nama, required this.nis, this.nilaiId, this.nilai});
}
