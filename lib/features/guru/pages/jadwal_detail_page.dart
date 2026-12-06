import 'package:material_ui/material_ui.dart';
import 'package:schoolcare/core/theme/app_colors.dart';
import 'package:schoolcare/features/guru/data/guru_repository.dart';
import 'package:schoolcare/features/guru/models/jadwal.dart';
import 'package:schoolcare/features/guru/pages/absensi_mengajar_page.dart';
import 'package:schoolcare/features/guru/pages/ganti_foto_page.dart';
import 'package:schoolcare/features/guru/pages/ubah_berita_acara_page.dart';
import 'package:schoolcare/features/guru/widgets/absensi_siswa_jam.dart';
import 'package:schoolcare/shared/widgets/section_header.dart';
import 'package:schoolcare/shared/widgets/status_badge.dart';
import 'package:schoolcare/shared/widgets/ticket_card.dart';

/// Satu jam pelajaran: absensi mengajar + berita acara + absensi siswa per jam pelajaran
/// (diisi guru mapel; absensi pagi wali kelas tampil sebagai acuan).
class JadwalDetailPage extends StatefulWidget {
  const JadwalDetailPage({super.key, required this.jadwal});

  final Jadwal jadwal;

  @override
  State<JadwalDetailPage> createState() => _JadwalDetailPageState();
}

class _JadwalDetailPageState extends State<JadwalDetailPage> {
  final _guruRepo = GuruRepository();
  late Jadwal _jadwal = widget.jadwal;

  /// Dinaikkan saat layar ditarik ke bawah, supaya absensi siswa dimuat ulang.
  int _versiSiswa = 0;

  /// Absen pertama kali (pilih Hadir / Tidak Hadir).
  Future<void> _absen() => _buka(AbsensiMengajarPage(jadwal: _jadwal));

  /// Membuka halaman ubah, lalu memuat ulang data absensi kalau ada yang tersimpan.
  Future<void> _buka(Widget halaman) async {
    final tersimpan = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => halaman));
    if (tersimpan != true) return;
    try {
      final semua = await _guruRepo.getJadwalHariIni();
      final baru = semua.where((j) => j.id == _jadwal.id).firstOrNull;
      if (baru != null && mounted) setState(() => _jadwal = baru);
    } catch (e) {
      debugPrint('JadwalDetailPage: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final j = _jadwal;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text('${j.mapel} • ${j.namaKelas}')),
      body: RefreshIndicator(
        onRefresh: () async => setState(() => _versiSiswa++),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            Text(
              'Jam ke-${j.jamKe} • ${j.rentangJam} • ${j.ruang ?? '-'}',
              style: const TextStyle(fontSize: 13, color: AppColors.white),
            ),

            // ------------------------------------------------ absensi mengajar
            const SectionHeader('Absensi Mengajar'),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: j.sudahDiabsen ? _isiAbsensi(j, theme) : _belumAbsen(),
              ),
            ),

            // ------------------------------------------------ absensi siswa per jam
            const SectionHeader('Absensi Siswa Jam Ini'),
            AbsensiSiswaJam(key: ValueKey(_versiSiswa), jadwalId: j.id, kelasId: j.kelasId),
          ],
        ),
      ),
    );
  }

  List<Widget> _belumAbsen() => [
    const Text(
      'Anda belum mengisi absensi untuk jam pelajaran ini.',
      style: TextStyle(fontSize: 13, color: AppColors.inkMuted),
    ),
    const SizedBox(height: 12),
    FilledButton.icon(
      icon: const Icon(Icons.how_to_reg_outlined),
      label: const Text('Absen Sekarang'),
      onPressed: _absen,
    ),
  ];

  List<Widget> _isiAbsensi(Jadwal j, ThemeData theme) => [
    Row(
      children: [
        Text(
          j.hadir ? 'Hadir' : 'Tidak hadir',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.ink),
        ),
        const Spacer(),
        StatusBadge(j.statusKelas),
      ],
    ),
    if (j.infoWaktu.isNotEmpty) Text(j.infoWaktu, style: theme.textTheme.bodySmall?.copyWith(fontSize: 11)),
    if (j.hadir) ...[
      const SizedBox(height: 12),
      const _Label('Berita acara'),
      j.beritaAcara == null
          ? const Text(
              'Belum diisi. Lengkapi di akhir pelajaran.',
              style: TextStyle(fontSize: 13, color: AppColors.warning, fontWeight: FontWeight.w600),
            )
          : Text(j.beritaAcara!, style: const TextStyle(fontSize: 13)),
    ],
    if (j.statusKelas == 'belajar_mandiri' && j.beritaAcara != null) ...[
      const SizedBox(height: 12),
      const _Label('Instruksi belajar mandiri'),
      Text(j.beritaAcara!, style: const TextStyle(fontSize: 13)),
    ],
    if (j.keterangan != null) ...[
      const SizedBox(height: 12),
      const _Label('Keterangan tidak hadir'),
      Text(j.keterangan!, style: const TextStyle(fontSize: 13)),
    ],
    if (j.guruPengganti != null) ...[
      const SizedBox(height: 12),
      Text('Guru pengganti: ${j.guruPengganti}', style: const TextStyle(fontSize: 13)),
    ],
    const SizedBox(height: 14),
    // Setelah absen, status kehadiran tidak bisa diubah lagi.
    // Yang masih bisa (khusus Hadir): berita acara (mis. dilengkapi di akhir pelajaran) dan foto bukti.
    if (j.hadir) ...[
      FilledButton.icon(
        icon: const Icon(Icons.edit_note),
        label: Text(j.beritaAcara == null ? 'Isi Berita Acara' : 'Ubah Berita Acara'),
        onPressed: () => _buka(UbahBeritaAcaraPage(jadwal: j)),
      ),
      const SizedBox(height: 8),
    ],
    // Tidak Hadir tidak memakai foto bukti, jadi tombol ganti foto hanya untuk Hadir.
    if (j.hadir)
      OutlinedButton.icon(
        icon: const Icon(Icons.photo_camera_outlined),
        label: const Text('Ganti Foto Bukti'),
        onPressed: () => _buka(GantiFotoPage(jadwal: j)),
      ),
  ];
}

class _Label extends StatelessWidget {
  const _Label(this.teks);

  final String teks;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 2),
    child: Text(
      teks,
      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.ink),
    ),
  );
}
