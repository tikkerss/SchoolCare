import 'package:material_ui/material_ui.dart';
import 'package:schoolcare/core/theme/app_colors.dart';
import 'package:schoolcare/features/guru/data/tugas_repository.dart';
import 'package:schoolcare/features/guru/models/tugas.dart';
import 'package:schoolcare/features/guru/pages/tugas_detail_page.dart';
import 'package:schoolcare/features/guru/pages/tugas_form_page.dart';
import 'package:schoolcare/shared/widgets/section_header.dart';
import 'package:schoolcare/shared/widgets/state_views.dart';
import 'package:schoolcare/shared/widgets/status_badge.dart';
import 'package:schoolcare/shared/widgets/ticket_card.dart';

/// Tab Info Kelas: tiga halaman (Tugas | Ulangan | Pengumuman) + filter per kelas, dan tombol tambah.
class TugasPage extends StatefulWidget {
  const TugasPage({super.key});

  @override
  State<TugasPage> createState() => _TugasPageState();
}

class _TugasPageState extends State<TugasPage> {
  final _repo = TugasRepository();
  late Future<List<TugasGuru>> _future = _repo.getTugasSaya();

  KelompokTugas _halaman = KelompokTugas.tugas;

  /// null = semua kelas
  String? _kelasId;

  void _muatUlang() => setState(() {
        _future = _repo.getTugasSaya();
      });

  Future<void> _buka(Widget halaman) async {
    await Navigator.push<void>(context, MaterialPageRoute(builder: (_) => halaman));
    if (mounted) _muatUlang();
  }

  @override
  Widget build(BuildContext context) {
    final namaHalaman = _halaman.label;
    final ikonHalaman = switch (_halaman) {
      KelompokTugas.tugas => Icons.assignment_outlined,
      KelompokTugas.ulangan => Icons.assignment_turned_in_outlined,
      KelompokTugas.pengumuman => Icons.campaign_outlined,
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Info Kelas')),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: Text('Tambah $namaHalaman'),
        onPressed: () => _buka(TugasFormPage(kelompokAwal: _halaman)),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          _muatUlang();
          await _future;
        },
        child: AsyncView<List<TugasGuru>>(
          future: _future,
          onRetry: _muatUlang,
          builder: (context, semua) {
            // Kelas yang punya tugas/ulangan, untuk filter
            final kelas = <String, String>{for (final t in semua) t.kelasId: t.namaKelas};
            final urutKelas = kelas.entries.toList()..sort((x, y) => x.value.compareTo(y.value));
            if (_kelasId != null && !kelas.containsKey(_kelasId)) _kelasId = null;

            final list = semua.where((t) => t.kelompok == _halaman && (_kelasId == null || t.kelasId == _kelasId));
            final pengumuman = _halaman == KelompokTugas.pengumuman;
            // Pengumuman: terbaru di atas. Tugas & ulangan: yang paling dekat di atas.
            final aktif = list.where((t) => !t.lewat).toList()
              ..sort((a, b) => pengumuman ? b.tenggat.compareTo(a.tenggat) : a.tenggat.compareTo(b.tenggat));
            final lewat = list.where((t) => t.lewat).toList();

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
              children: [
                // ---- pilih halaman: Tugas | Ulangan | Pengumuman
                SegmentedButton<KelompokTugas>(
                  segments: const [
                    ButtonSegment(value: KelompokTugas.tugas, label: Text('Tugas')),
                    ButtonSegment(value: KelompokTugas.ulangan, label: Text('Ulangan')),
                    ButtonSegment(value: KelompokTugas.pengumuman, label: Text('Pengumuman')),
                  ],
                  selected: {_halaman},
                  showSelectedIcon: false,
                  onSelectionChanged: (v) => setState(() => _halaman = v.first),
                ),
                const SizedBox(height: 12),

                // ---- filter kelas (dropdown, supaya tetap rapi walau kelasnya banyak)
                if (urutKelas.length > 1)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14)),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String?>(
                        value: _kelasId,
                        isExpanded: true,
                        icon: const Icon(Icons.filter_list, color: AppColors.pink),
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.ink),
                        items: [
                          const DropdownMenuItem<String?>(value: null, child: Text('Semua kelas')),
                          for (final k in urutKelas)
                            DropdownMenuItem<String?>(value: k.key, child: Text('Kelas ${k.value}')),
                        ],
                        onChanged: (v) => setState(() => _kelasId = v),
                      ),
                    ),
                  ),

                if (aktif.isEmpty && lewat.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 48),
                    child: EmptyState(
                      message: _kelasId == null
                          ? 'Belum ada ${namaHalaman.toLowerCase()}.\nTekan "Tambah $namaHalaman" untuk membuat yang pertama.'
                          : 'Belum ada ${namaHalaman.toLowerCase()} untuk kelas ${kelas[_kelasId]}.',
                      icon: ikonHalaman,
                    ),
                  ),
                if (aktif.isNotEmpty) ...[
                  SectionHeader(pengumuman ? 'Pengumuman' : 'Akan datang'),
                  for (final t in aktif) _TugasCard(tugas: t, onTap: () => _buka(TugasDetailPage(tugas: t))),
                ],
                if (lewat.isNotEmpty) ...[
                  const SectionHeader('Sudah lewat'),
                  for (final t in lewat) _TugasCard(tugas: t, onTap: () => _buka(TugasDetailPage(tugas: t))),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TugasCard extends StatelessWidget {
  const _TugasCard({required this.tugas, required this.onTap});

  final TugasGuru tugas;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final semuaDinilai = tugas.jumlahSiswa > 0 && tugas.dinilai >= tugas.jumlahSiswa;
    const kecil = TextStyle(fontSize: 11, color: AppColors.inkMuted);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SoftCard(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Judul pakai lebar penuh supaya tidak terpotong (mis. "Ujian Voli").
            Text(
              tugas.judul,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.ink),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                StatusPill(label: tugas.mapel, gaya: GayaChip.softPink),
                StatusPill(
                  label: tugas.labelJenis,
                  gaya: switch (tugas.kelompok) {
                    KelompokTugas.tugas => GayaChip.softYellow,
                    KelompokTugas.ulangan => GayaChip.orange,
                    KelompokTugas.pengumuman => GayaChip.putih,
                  },
                ),
                Text('Kelas ${tugas.namaKelas}', style: const TextStyle(fontSize: 12, color: AppColors.inkMuted)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.event_outlined, size: 16, color: tugas.lewat ? AppColors.pink : AppColors.inkMuted),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    tugas.keteranganTanggal,
                    style: kecil.copyWith(color: tugas.lewat ? AppColors.pink : null),
                  ),
                ),
                if (tugas.dinilaiSiswa)
                  StatusPill(
                  label: 'Dinilai ${tugas.dinilai}/${tugas.jumlahSiswa}',
                  gaya: semuaDinilai ? GayaChip.pink : GayaChip.softYellow,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
