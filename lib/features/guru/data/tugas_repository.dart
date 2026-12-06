import 'package:flutter/foundation.dart';
import 'package:schoolcare/core/config/supabase_config.dart';
import 'package:schoolcare/core/utils/fmt.dart';
import 'package:schoolcare/features/guru/models/tugas.dart';

/// Tugas, ulangan & penilaian (mirip Google Classroom), langsung dari Supabase.
///
/// Tabel: `tugas` (tugas), `ujian` (ulangan harian / UTS / UAS), dan `nilai`
/// (nilai per siswa; jenis = tugas / ulangan_harian / uts / uas). Ketiganya dibaca juga
/// oleh tampilan Orang Tua. Nilai final rapor diisi terpisah di Rekap Nilai (tabel nilai_akhir).
class TugasRepository {
  String get _uid => supabase.auth.currentUser!.id;

  Future<({String id, String semester})> _tahunAjaranAktif() async {
    final row = await supabase
        .from('tahun_ajaran')
        .select('id, semester_aktif')
        .eq('is_active', true)
        .maybeSingle();
    if (row == null) throw Exception('Belum ada tahun ajaran aktif.');
    return (id: row['id'] as String, semester: row['semester_aktif'] as String);
  }

  // ------------------------------------------------------------------ pilihan kelas & mapel

  /// Kelas + mapel yang diajar guru ini pada semester aktif (diambil dari jadwal).
  Future<List<KelasMapel>> getKelasMapel() async {
    final ta = await _tahunAjaranAktif();
    final rows = await supabase
        .from('jadwal_pelajaran')
        .select('kelas_id, mapel_id, kelas!inner(nama_kelas, tingkat, tahun_ajaran_id), mata_pelajaran(nama)')
        .eq('guru_id', _uid)
        .eq('semester', ta.semester)
        .eq('kelas.tahun_ajaran_id', ta.id);

    final unik = <String, KelasMapel>{};
    for (final r in rows) {
      final km = KelasMapel(
        kelasId: r['kelas_id'] as String,
        namaKelas: r['kelas']['nama_kelas'] as String,
        mapelId: r['mapel_id'] as String,
        mapel: (r['mata_pelajaran']?['nama'] as String?) ?? '-',
      );
      unik[km.kunci] = km;
    }
    final hasil = unik.values.toList()
      ..sort((a, b) {
        final k = a.namaKelas.compareTo(b.namaKelas);
        return k != 0 ? k : a.mapel.compareTo(b.mapel);
      });
    return hasil;
  }

  // ------------------------------------------------------------------ tugas

  /// Tugas & ulangan buatan guru ini pada tahun ajaran aktif, terbaru di atas.
  Future<List<TugasGuru>> getTugasSaya() async {
    final ta = await _tahunAjaranAktif();
    final tugas = await supabase
        .from('tugas')
        .select(
          'id, judul, deskripsi, tenggat, kelas_id, mapel_id, '
          'kelas!inner(nama_kelas, tahun_ajaran_id), mata_pelajaran(nama)',
        )
        .eq('guru_id', _uid)
        .eq('kelas.tahun_ajaran_id', ta.id);
    final ujian = await supabase
        .from('ujian')
        .select(
          'id, jenis, judul, materi, tanggal, kelas_id, mapel_id, '
          'kelas!inner(nama_kelas, tahun_ajaran_id), mata_pelajaran(nama)',
        )
        .eq('guru_id', _uid)
        .inFilter('jenis', JenisPenilaian.ulangan)
        .eq('kelas.tahun_ajaran_id', ta.id);
    // Pengumuman kelas. Kalau tabelnya belum dibuat Backend, tugas & ulangan tetap tampil.
    var pengumuman = <Map<String, dynamic>>[];
    try {
      pengumuman = await supabase
          .from('pengumuman_kelas')
          .select(
            'id, judul, isi, diperlukan_pada, created_at, kelas_id, mapel_id, '
            'kelas!inner(nama_kelas, tahun_ajaran_id), mata_pelajaran(nama)',
          )
          .eq('guru_id', _uid)
          .eq('kelas.tahun_ajaran_id', ta.id);
    } catch (e) {
      debugPrint('TugasRepository pengumuman_kelas: $e');
    }
    final daftarPengumuman = [for (final r in pengumuman) TugasGuru.fromPengumuman(r)];
    if (tugas.isEmpty && ujian.isEmpty) return daftarPengumuman..sort((x, y) => y.tenggat.compareTo(x.tenggat));

    // jumlah siswa yang sudah dinilai per tugas / ulangan
    final dinilai = <String, int>{};
    void hitung(List<Map<String, dynamic>> rows, String kolom) {
      for (final n in rows) {
        final id = n[kolom] as String;
        dinilai[id] = (dinilai[id] ?? 0) + 1;
      }
    }

    if (tugas.isNotEmpty) {
      hitung(
        await supabase.from('nilai').select('tugas_id').inFilter('tugas_id', [for (final r in tugas) r['id'] as String]),
        'tugas_id',
      );
    }
    if (ujian.isNotEmpty) {
      hitung(
        await supabase.from('nilai').select('ujian_id').inFilter('ujian_id', [for (final r in ujian) r['id'] as String]),
        'ujian_id',
      );
    }

    // jumlah siswa aktif per kelas
    final kelasIds = {for (final r in [...tugas, ...ujian]) r['kelas_id'] as String}.toList();
    final siswa = await supabase.from('siswa').select('kelas_id').eq('status', 'aktif').inFilter('kelas_id', kelasIds);
    final perKelas = <String, int>{};
    for (final s in siswa) {
      final id = s['kelas_id'] as String;
      perKelas[id] = (perKelas[id] ?? 0) + 1;
    }

    final hasil = [
      for (final r in tugas)
        TugasGuru.fromJson(r, dinilai: dinilai[r['id']] ?? 0, jumlahSiswa: perKelas[r['kelas_id']] ?? 0),
      for (final r in ujian)
        TugasGuru.fromUjian(r, dinilai: dinilai[r['id']] ?? 0, jumlahSiswa: perKelas[r['kelas_id']] ?? 0),
      ...daftarPengumuman,
    ]..sort((x, y) => y.tenggat.compareTo(x.tenggat));
    return hasil;
  }

  /// Membuat ([id] = null) atau mengubah tugas / ulangan / pengumuman.
  /// [jenis] 'tugas' → tabel tugas ([tenggat] = deadline);
  /// 'ulangan_harian' | 'uts' | 'uas' → tabel ujian ([tenggat] = tanggal ulangan, [deskripsi] = materi);
  /// 'pengumuman' → tabel pengumuman_kelas ([deskripsi] = isi, [diperlukanPada] opsional, [tenggat] diabaikan).
  /// Kelompoknya (tugas / ulangan / pengumuman) tidak bisa berpindah setelah dibuat.
  Future<void> simpanTugas({
    String? id,
    String jenis = JenisPenilaian.tugas,
    required KelasMapel kelasMapel,
    required String judul,
    String? deskripsi,
    required DateTime tenggat,
    DateTime? diperlukanPada,
  }) async {
    if (jenis == JenisPenilaian.pengumuman) {
      final data = {
        'kelas_id': kelasMapel.kelasId,
        'mapel_id': kelasMapel.mapelId,
        'judul': judul,
        'isi': deskripsi ?? '',
        'diperlukan_pada': diperlukanPada == null ? null : Fmt.db(diperlukanPada),
      };
      if (id == null) {
        await supabase.from('pengumuman_kelas').insert({...data, 'guru_id': _uid});
        return;
      }
      final hasil =
          await supabase.from('pengumuman_kelas').update(data).eq('id', id).eq('guru_id', _uid).select('id');
      if (hasil.isEmpty) throw Exception('Tidak bisa diubah.');
      return;
    }

    final ulangan = jenis != JenisPenilaian.tugas;
    final isi = (deskripsi == null || deskripsi.isEmpty) ? null : deskripsi;
    final tabel = ulangan ? 'ujian' : 'tugas';
    final data = <String, dynamic>{
      'kelas_id': kelasMapel.kelasId,
      'mapel_id': kelasMapel.mapelId,
      'judul': judul,
      if (ulangan) ...{
        'jenis': jenis,
        'materi': isi,
        'tanggal': Fmt.db(tenggat),
      } else ...{
        'deskripsi': isi,
        'tenggat': tenggat.toUtc().toIso8601String(),
      },
    };

    if (id == null) {
      await supabase.from(tabel).insert({...data, 'guru_id': _uid});
      return;
    }
    final hasil = await supabase.from(tabel).update(data).eq('id', id).eq('guru_id', _uid).select('id');
    if (hasil.isEmpty) throw Exception('Tidak bisa diubah.');
    // judul & jenis nilai mengikuti tugas/ulangan, supaya di tampilan orang tua tetap sama
    await supabase.from('nilai').update({'judul': judul, 'jenis': jenis}).eq(ulangan ? 'ujian_id' : 'tugas_id', id);
  }

  /// Menghapus tugas / ulangan beserta nilainya, atau pengumuman.
  Future<void> hapusTugas(TugasGuru tugas) async {
    if (tugas.dinilaiSiswa) await supabase.from('nilai').delete().eq(tugas.kolomNilai, tugas.id);
    final hasil = await supabase.from(tugas.tabel).delete().eq('id', tugas.id).eq('guru_id', _uid).select('id');
    if (hasil.isEmpty) throw Exception('Tidak bisa dihapus.');
  }

  // ------------------------------------------------------------------ penilaian

  /// Semua siswa aktif di kelas tugas/ulangan + nilainya (null = belum dinilai).
  Future<List<NilaiSiswa>> getNilaiTugas(TugasGuru tugas) async {
    final siswa = await supabase
        .from('siswa')
        .select('id, nis, nama_lengkap')
        .eq('kelas_id', tugas.kelasId)
        .eq('status', 'aktif')
        .order('nama_lengkap');
    final nilai = await supabase.from('nilai').select('id, siswa_id, nilai').eq(tugas.kolomNilai, tugas.id);
    final perSiswa = {for (final n in nilai) n['siswa_id'] as String: n};

    return [
      for (final s in siswa)
        NilaiSiswa(
          siswaId: s['id'] as String,
          nama: s['nama_lengkap'] as String,
          nis: s['nis'] as String,
          nilaiId: perSiswa[s['id']]?['id'] as String?,
          nilai: (perSiswa[s['id']]?['nilai'] as num?)?.toDouble(),
        ),
    ];
  }

  /// Menyimpan nilai. [nilaiBaru]: siswaId → nilai (null = kosongkan/hapus nilai).
  Future<void> simpanNilai(TugasGuru tugas, List<NilaiSiswa> lama, Map<String, double?> nilaiBaru) async {
    final ta = await _tahunAjaranAktif();
    final tambah = <Map<String, dynamic>>[];

    for (final s in lama) {
      if (!nilaiBaru.containsKey(s.siswaId)) continue;
      final baru = nilaiBaru[s.siswaId];
      if (baru == s.nilai) continue;

      if (s.nilaiId == null) {
        if (baru == null) continue;
        tambah.add({
          'siswa_id': s.siswaId,
          'mapel_id': tugas.mapelId,
          'guru_id': _uid,
          'tahun_ajaran_id': ta.id,
          'semester': ta.semester,
          'jenis': tugas.jenis,
          tugas.kolomNilai: tugas.id,
          'judul': tugas.judul,
          'nilai': baru,
        });
      } else if (baru == null) {
        await supabase.from('nilai').delete().eq('id', s.nilaiId!);
      } else {
        await supabase.from('nilai').update({'nilai': baru}).eq('id', s.nilaiId!);
      }
    }
    if (tambah.isNotEmpty) await supabase.from('nilai').insert(tambah);
  }
}
