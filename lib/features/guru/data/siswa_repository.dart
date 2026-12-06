import 'package:schoolcare/core/config/supabase_config.dart';
import 'package:schoolcare/core/utils/fmt.dart';
import 'package:schoolcare/features/guru/models/siswa_kelas.dart';

/// Daftar siswa + absensi per jam pelajaran.
///
/// - Absensi pagi (`absensi_siswa`) diisi wali kelas; di sini hanya dibaca sebagai acuan.
/// - Absensi jam ini (`absensi_mapel`) diisi guru mapel untuk jam pelajarannya sendiri,
///   jadi siswa yang pagi hadir tetapi tidak masuk di jam siang tetap tercatat.
/// RLS: hanya guru pemilik (atau pengganti) jam pelajaran itu, dan hanya pada hari ini.
class SiswaRepository {
  String get _uid => supabase.auth.currentUser!.id;

  Future<DaftarSiswa> getSiswaJam({required String jadwalId, required String kelasId}) async {
    final hariIni = Fmt.db(DateTime.now());

    final siswa = await supabase
        .from('siswa')
        .select('id, nis, nama_lengkap')
        .eq('kelas_id', kelasId)
        .eq('status', 'aktif')
        .order('nama_lengkap');
    if (siswa.isEmpty) return const DaftarSiswa([]);

    final pagi = await supabase
        .from('absensi_siswa')
        .select('siswa_id, status, keterangan')
        .eq('kelas_id', kelasId)
        .eq('tanggal', hariIni);
    final perPagi = {for (final a in pagi) a['siswa_id'] as String: a};

    final jam = await supabase
        .from('absensi_mapel')
        .select('siswa_id, status, keterangan')
        .eq('jadwal_id', jadwalId)
        .eq('tanggal', hariIni);
    final perJam = {for (final a in jam) a['siswa_id'] as String: a};

    return DaftarSiswa([
      for (final s in siswa)
        SiswaKelas(
          id: s['id'] as String,
          nama: s['nama_lengkap'] as String,
          nis: s['nis'] as String,
          statusPagi: perPagi[s['id']]?['status'] as String?,
          keteranganPagi: perPagi[s['id']]?['keterangan'] as String?,
          statusJam: perJam[s['id']]?['status'] as String?,
          keteranganJam: perJam[s['id']]?['keterangan'] as String?,
        ),
    ]);
  }

  /// Simpan (atau perbarui) absensi semua siswa untuk jam pelajaran ini, hari ini.
  Future<void> simpanAbsensiJam({
    required String jadwalId,
    required List<({String siswaId, String status, String? keterangan})> baris,
  }) async {
    if (baris.isEmpty) return;
    final hariIni = Fmt.db(DateTime.now());
    await supabase.from('absensi_mapel').upsert(
      [
        for (final b in baris)
          {
            'jadwal_id': jadwalId,
            'siswa_id': b.siswaId,
            'tanggal': hariIni,
            'status': b.status,
            'keterangan': (b.keterangan ?? '').trim().isEmpty ? null : b.keterangan!.trim(),
            'dicatat_oleh': _uid,
          },
      ],
      onConflict: 'jadwal_id,siswa_id,tanggal',
    );
  }
}
