import 'package:flutter/foundation.dart';
import 'package:schoolcare/core/config/supabase_config.dart';
import 'package:schoolcare/features/guru/data/tugas_repository.dart';
import 'package:schoolcare/features/guru/models/rekap_nilai.dart';
import 'package:schoolcare/features/guru/models/tugas.dart';

/// Rekap nilai per kelas & mapel + nilai final.
///
/// Nilai final dihitung guru DI LUAR aplikasi (bobot tugas/ulangan/UTS/UAS ditentukan
/// sekolah), lalu dimasukkan di sini ke tabel `nilai_akhir`. Wali kelas memakai nilai
/// final ini sebagai nilai rapor.
class RekapNilaiRepository {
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

  /// Kelas + mapel yang diajar guru ini (sama dengan pilihan saat membuat tugas).
  Future<List<KelasMapel>> getKelasMapel() => TugasRepository().getKelasMapel();

  Future<RekapNilai> getRekap(KelasMapel km) async {
    final ta = await _tahunAjaranAktif();
    final siswa = await supabase
        .from('siswa')
        .select('id, nis, nama_lengkap')
        .eq('kelas_id', km.kelasId)
        .eq('status', 'aktif')
        .order('nama_lengkap');
    if (siswa.isEmpty) return const RekapNilai([], nilaiAkhirAktif: true);
    final ids = [for (final s in siswa) s['id'] as String];

    // Semua nilai tugas & ulangan mapel ini, semester ini (acuan).
    final nilai = await supabase
        .from('nilai')
        .select('siswa_id, jenis, judul, nilai')
        .eq('mapel_id', km.mapelId)
        .eq('tahun_ajaran_id', ta.id)
        .eq('semester', ta.semester)
        .inFilter('siswa_id', ids);
    final perSiswa = <String, List<NilaiRingkas>>{};
    for (final n in nilai) {
      perSiswa.putIfAbsent(n['siswa_id'] as String, () => []).add(
            NilaiRingkas(
              jenis: n['jenis'] as String,
              judul: n['judul'] as String,
              nilai: (n['nilai'] as num).toDouble(),
            ),
          );
    }

    // Nilai final. Kalau tabelnya belum dibuat Backend, rekap tetap tampil.
    var aktif = true;
    var akhir = <String, Map<String, dynamic>>{};
    try {
      final rows = await supabase
          .from('nilai_akhir')
          .select('id, siswa_id, nilai')
          .eq('mapel_id', km.mapelId)
          .eq('tahun_ajaran_id', ta.id)
          .eq('semester', ta.semester)
          .inFilter('siswa_id', ids);
      akhir = {for (final r in rows) r['siswa_id'] as String: r};
    } catch (e) {
      debugPrint('RekapNilaiRepository nilai_akhir: $e');
      aktif = false;
    }

    return RekapNilai(
      [
        for (final s in siswa)
          RekapSiswa(
            siswaId: s['id'] as String,
            nama: s['nama_lengkap'] as String,
            nis: s['nis'] as String,
            nilai: perSiswa[s['id']] ?? const [],
            nilaiAkhirId: akhir[s['id']]?['id'] as String?,
            nilaiAkhir: (akhir[s['id']]?['nilai'] as num?)?.toDouble(),
          ),
      ],
      nilaiAkhirAktif: aktif,
    );
  }

  /// Menyimpan nilai final. [nilaiBaru]: siswaId → nilai (null = kosongkan/hapus).
  /// Hanya siswa yang nilainya berubah yang dikirim.
  Future<void> simpanNilaiAkhir(KelasMapel km, List<RekapSiswa> lama, Map<String, double?> nilaiBaru) async {
    final ta = await _tahunAjaranAktif();
    final simpan = <Map<String, dynamic>>[];
    final hapus = <String>[];

    for (final s in lama) {
      if (!nilaiBaru.containsKey(s.siswaId)) continue;
      final baru = nilaiBaru[s.siswaId];
      if (baru == s.nilaiAkhir) continue;
      if (baru == null) {
        if (s.nilaiAkhirId != null) hapus.add(s.nilaiAkhirId!);
      } else {
        simpan.add({
          'siswa_id': s.siswaId,
          'mapel_id': km.mapelId,
          'tahun_ajaran_id': ta.id,
          'semester': ta.semester,
          'nilai': baru,
          'guru_id': _uid,
        });
      }
    }

    if (simpan.isNotEmpty) {
      await supabase.from('nilai_akhir').upsert(simpan, onConflict: 'siswa_id,mapel_id,tahun_ajaran_id,semester');
    }
    if (hapus.isNotEmpty) {
      await supabase.from('nilai_akhir').delete().inFilter('id', hapus);
    }
  }
}
