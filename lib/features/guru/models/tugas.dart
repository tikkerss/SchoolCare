import 'package:schoolcare/core/utils/fmt.dart';

/// Kombinasi kelas + mapel yang diajar guru (dari jadwal), untuk pilihan saat membuat tugas.
class KelasMapel {
  final String kelasId, namaKelas, mapelId, mapel;

  const KelasMapel({required this.kelasId, required this.namaKelas, required this.mapelId, required this.mapel});

  String get kunci => '$kelasId|$mapelId';
  String get label => '$mapel • Kelas $namaKelas';
}

/// Jenis item yang dibuat guru di tab Tugas. Kode tugas & ulangan sama dengan enum
/// `jenis_penilaian` (tabel nilai) dan `jenis_ujian` (tabel ujian) di Supabase.
/// Pengumuman disimpan di tabel `pengumuman_kelas` dan tidak dinilai.
class JenisPenilaian {
  JenisPenilaian._();

  static const tugas = 'tugas';
  static const ulanganHarian = 'ulangan_harian';
  static const uts = 'uts';
  static const uas = 'uas';
  static const pengumuman = 'pengumuman';

  static const ulangan = [ulanganHarian, uts, uas];

  static String label(String jenis) => switch (jenis) {
        tugas => 'Tugas',
        ulanganHarian => 'Ulangan Harian',
        uts => 'UTS',
        uas => 'UAS',
        pengumuman => 'Pengumuman',
        _ => jenis,
      };
}

/// Tiga halaman di tab Tugas.
enum KelompokTugas {
  tugas('Tugas'),
  ulangan('Ulangan'),
  pengumuman('Pengumuman');

  const KelompokTugas(this.label);
  final String label;

  static KelompokTugas dari(String jenis) => jenis == JenisPenilaian.tugas
      ? tugas
      : jenis == JenisPenilaian.pengumuman
          ? pengumuman
          : ulangan;

  /// Jenis bawaan saat membuat item baru di halaman ini.
  String get jenisAwal => switch (this) {
        tugas => JenisPenilaian.tugas,
        ulangan => JenisPenilaian.ulanganHarian,
        pengumuman => JenisPenilaian.pengumuman,
      };
}

/// Satu tugas (tabel `tugas`), ulangan (tabel `ujian`), atau pengumuman
/// (tabel `pengumuman_kelas`) buatan guru yang login.
class TugasGuru {
  final String id, judul, kelasId, namaKelas, mapelId, mapel;

  /// 'tugas' | 'ulangan_harian' | 'uts' | 'uas' (lihat [JenisPenilaian]).
  final String jenis;

  /// Tugas: petunjuk. Ulangan: materi. Pengumuman: isi pengumuman.
  final String? deskripsi;

  /// Tugas: deadline (tanggal + jam). Ulangan: tanggal pelaksanaan (jam 00:00).
  /// Pengumuman: [diperlukanPada], atau waktu dibuat kalau tidak ada (untuk urutan).
  final DateTime tenggat;

  /// Pengumuman saja: barang/kegiatan diperlukan pada tanggal ini (opsional).
  final DateTime? diperlukanPada;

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
    this.diperlukanPada,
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

  /// Baris tabel `pengumuman_kelas`.
  factory TugasGuru.fromPengumuman(Map<String, dynamic> j) {
    final perlu = j['diperlukan_pada'] == null ? null : DateTime.parse(j['diperlukan_pada'] as String);
    return TugasGuru(
      id: j['id'] as String,
      jenis: JenisPenilaian.pengumuman,
      judul: j['judul'] as String,
      deskripsi: j['isi'] as String?,
      diperlukanPada: perlu,
      tenggat: perlu ?? DateTime.parse(j['created_at'] as String).toLocal(),
      kelasId: j['kelas_id'] as String,
      namaKelas: j['kelas']['nama_kelas'] as String,
      mapelId: j['mapel_id'] as String,
      mapel: (j['mata_pelajaran']?['nama'] as String?) ?? '-',
    );
  }

  KelompokTugas get kelompok => KelompokTugas.dari(jenis);
  bool get ulangan => kelompok == KelompokTugas.ulangan;
  bool get pengumuman => kelompok == KelompokTugas.pengumuman;

  /// Pengumuman tidak dinilai.
  bool get dinilaiSiswa => !pengumuman;
  String get labelJenis => JenisPenilaian.label(jenis);

  /// Tabel sumber & kolom penghubung di tabel nilai.
  String get tabel => switch (kelompok) {
        KelompokTugas.tugas => 'tugas',
        KelompokTugas.ulangan => 'ujian',
        KelompokTugas.pengumuman => 'pengumuman_kelas',
      };
  String get kolomNilai => ulangan ? 'ujian_id' : 'tugas_id';

  /// Tugas: lewat deadline. Ulangan / pengumuman: tanggalnya sudah lewat
  /// (hari ini belum dianggap lewat). Pengumuman tanpa tanggal tidak pernah lewat.
  bool get lewat {
    final n = DateTime.now();
    final hariIni = DateTime(n.year, n.month, n.day);
    return switch (kelompok) {
      KelompokTugas.tugas => tenggat.isBefore(n),
      KelompokTugas.ulangan => tenggat.isBefore(hariIni),
      KelompokTugas.pengumuman => diperlukanPada?.isBefore(hariIni) ?? false,
    };
  }

  /// Teks tanggal di kartu, mis. "Deadline 5 Des 2026, 20:00" / "Tanggal 3 Des 2026" /
  /// "Diperlukan 8 Des 2026" / "Dibagikan 6 Des 2026".
  String get keteranganTanggal => switch (kelompok) {
        KelompokTugas.tugas => 'Deadline ${_fmtWaktu(tenggat)}',
        KelompokTugas.ulangan => 'Tanggal ${_fmtTanggal(tenggat)}',
        KelompokTugas.pengumuman =>
          diperlukanPada != null ? 'Diperlukan ${_fmtTanggal(diperlukanPada!)}' : 'Dibagikan ${_fmtTanggal(tenggat)}',
      };

  static String _fmtTanggal(DateTime d) => Fmt.tanggal(d);
  static String _fmtWaktu(DateTime d) => Fmt.waktu(d);

  KelasMapel get kelasMapel => KelasMapel(kelasId: kelasId, namaKelas: namaKelas, mapelId: mapelId, mapel: mapel);
}

/// Nilai satu siswa untuk satu tugas/ulangan (baris tabel `nilai`).
class NilaiSiswa {
  final String siswaId, nama, nis;
  final String? nilaiId; // null = belum dinilai
  final double? nilai;

  const NilaiSiswa({required this.siswaId, required this.nama, required this.nis, this.nilaiId, this.nilai});
}
