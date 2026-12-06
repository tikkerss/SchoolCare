import 'package:material_ui/material_ui.dart';
import 'package:schoolcare/core/theme/app_colors.dart';
import 'package:schoolcare/features/orang_tua/data/ortu_models.dart';
import 'package:schoolcare/features/orang_tua/data/ortu_repository.dart';
import 'package:schoolcare/features/orang_tua/widgets/ortu_ui.dart';
import 'package:schoolcare/shared/widgets/emotikon_kehadiran.dart';
import 'package:schoolcare/shared/widgets/gemes.dart';
import 'package:schoolcare/shared/widgets/permukaan.dart';
import 'package:schoolcare/shared/widgets/status_badge.dart';

/// Catatan guru mapel tentang kehadiran anak di jam pelajarannya (tabel `absensi_mapel`).
///
/// PENTING: ini hanya INFORMASI untuk orang tua. Kehadiran resmi anak tetap mengikuti
/// absen pagi dari wali kelas, jadi widget di file ini tidak mengubah rekap / kalender kehadiran.

/// Kotak kuning peringatan: anak hadir saat absen pagi, tetapi dicatat tidak masuk di jam ini.
class PerhatianMapel extends StatelessWidget {
  const PerhatianMapel({super.key, required this.status});

  /// Status di jam pelajaran: 'izin' | 'sakit' | 'alpa'.
  final String status;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: AppColors.softYellow, borderRadius: BorderRadius.circular(8)),
        child: Text(
          'Hadir saat absen pagi, tetapi dicatat ${StatusBadge.labelOf(status).toLowerCase()} di jam ini.',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.black),
        ),
      );
}

/// Baris ringkas "Kehadiran di jam ini" untuk kartu aktivitas dan beranda.
/// [catatan] null = guru belum mencatat jam ini.
class BarisKehadiranMapel extends StatelessWidget {
  const BarisKehadiranMapel({super.key, this.catatan, this.perhatian = false});

  final AbsensiMapel? catatan;
  final bool perhatian;

  @override
  Widget build(BuildContext context) {
    final c = catatan;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        runSpacing: 4,
        children: [
          const Icon(Icons.how_to_reg_outlined, size: 14, color: AppColors.inkMuted),
          const Text('Kehadiran di jam ini', style: TextStyle(fontSize: 11, color: AppColors.inkMuted)),
          if (c != null)
            StatusChip(c.status)
          else
            const Text(
              'Belum dicatat guru',
              style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: AppColors.inkMuted),
            ),
        ],
      ),
      if (c?.keterangan != null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(c!.keterangan!, style: const TextStyle(fontSize: 12)),
        ),
      if (perhatian && c != null) ...[
        const SizedBox(height: 6),
        PerhatianMapel(status: c.status),
      ],
    ]);
  }
}

typedef _DataSeksi = (List<AktivitasKelas>, KehadiranMapelHari);

/// Bagian "Catatan kehadiran per mapel" di tab Kehadiran, untuk satu tanggal.
/// Diperbarui otomatis (realtime) saat guru mapel menyimpan catatan.
/// Beri `key: ValueKey(tanggal)` supaya state-nya baru setiap ganti tanggal.
class KehadiranMapelSection extends StatefulWidget {
  const KehadiranMapelSection({super.key, required this.anak, required this.tanggal});

  final Anak anak;
  final DateTime tanggal;

  @override
  State<KehadiranMapelSection> createState() => _KehadiranMapelSectionState();
}

class _KehadiranMapelSectionState extends State<KehadiranMapelSection> {
  final _repo = OrtuRepository();
  late Future<_DataSeksi> _future = _muat();
  late final VoidCallback _berhentiPantau;

  @override
  void initState() {
    super.initState();
    void muatUlang() {
      if (mounted) {
        setState(() {
          _future = _muat();
        });
      }
    }

    // Catatan guru mapel berubah, atau absen pagi berubah (mempengaruhi tanda "perlu diperhatikan").
    final berhenti1 = _repo.pantauAbsensiMapel(widget.anak.siswaId, muatUlang);
    final berhenti2 = _repo.pantauAbsensi(widget.anak.siswaId, muatUlang);
    _berhentiPantau = () {
      berhenti1();
      berhenti2();
    };
  }

  @override
  void dispose() {
    _berhentiPantau();
    super.dispose();
  }

  Future<_DataSeksi> _muat() {
    final kelasId = widget.anak.kelasId;
    return (
      kelasId == null ? Future.value(<AktivitasKelas>[]) : _repo.getAktivitasHarian(kelasId, widget.tanggal),
      _repo.getKehadiranMapel(widget.anak.siswaId, widget.tanggal),
    ).wait;
  }

  @override
  Widget build(BuildContext context) {
    // Hari yang belum tiba belum mungkin punya catatan.
    if (DateUtils.dateOnly(widget.tanggal).isAfter(DateUtils.dateOnly(DateTime.now()))) {
      return const SizedBox.shrink();
    }
    final redup = TextStyle(fontSize: 12, color: Permukaan.teksRedup(context));

    return FutureBuilder<_DataSeksi>(
      future: _future,
      builder: (context, snap) {
        // Saat dimuat ulang (realtime), data lama tetap tampil sampai data baru datang.
        if (!snap.hasData) {
          if (snap.hasError) {
            debugPrint('KehadiranMapelSection: ${snap.error}');
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const JudulBagian('Catatan kehadiran per mapel'),
              Text('Catatan guru mapel belum dapat dimuat.', style: redup),
            ]);
          }
          return const SizedBox(height: 60, child: MemuatView());
        }

        final (aktivitas, kehadiran) = snap.data!;
        final baris = [for (final a in aktivitas) if (kehadiran.perJadwal.containsKey(a.jadwalId)) a];

        // Akhir pekan / tidak ada jadwal: tidak ada yang perlu ditampilkan.
        if (aktivitas.isEmpty && baris.isEmpty) return const SizedBox.shrink();

        final masuk = baris.where((a) => kehadiran.perJadwal[a.jadwalId]!.masuk).length;

        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const JudulBagian('Catatan kehadiran per mapel'),
          if (baris.isEmpty)
            const _KosongMapel()
          else ...[
            Text('Tercatat masuk di $masuk dari ${baris.length} jam yang diabsen guru mata pelajaran.', style: redup),
            const SizedBox(height: 2),
            Text('Info dari guru mapel. Kehadiran resmi tetap mengikuti absen pagi wali kelas.', style: redup),
            const SizedBox(height: 10),
            for (final a in baris)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _KartuMapel(
                  a: a,
                  catatan: kehadiran.perJadwal[a.jadwalId]!,
                  perhatian: kehadiran.perluPerhatian(a.jadwalId),
                ),
              ),
          ],
        ]);
      },
    );
  }
}

/// Keadaan kosong: maskot Tasi + "Belum ada catatan dari guru."
class _KosongMapel extends StatelessWidget {
  const _KosongMapel();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(children: [
          const MaskotTasi(size: 96),
          const SizedBox(height: 8),
          Text(
            'Belum ada catatan dari guru.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Permukaan.teksRedup(context)),
          ),
        ]),
      );
}

/// Satu catatan guru mapel sebagai balon chat putih, sama gayanya dengan riwayat status
/// di tab Kehadiran: label pill oranye "Bu Sri · Matematika · 07.00" + emotikon status.
class _KartuMapel extends StatelessWidget {
  const _KartuMapel({required this.a, required this.catatan, required this.perhatian});

  final AktivitasKelas a;
  final AbsensiMapel catatan;
  final bool perhatian;

  @override
  Widget build(BuildContext context) => BalonChat(
        label: '${a.guruMengajar} · ${a.mapel} · ${OrtuFmt.jam(a.jamMulai).replaceAll(':', '.')}',
        warnaLabel: AppColors.orange,
        padding: const EdgeInsets.fromLTRB(14, 18, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            EmotikonKehadiran(catatan.status, size: 36),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                StatusChip(catatan.status),
                if (catatan.keterangan != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(catatan.keterangan!, style: const TextStyle(fontSize: 12, color: AppColors.ink)),
                  ),
              ]),
            ),
          ]),
          if (perhatian) ...[
            const SizedBox(height: 8),
            PerhatianMapel(status: catatan.status),
          ],
        ]),
      );
}
