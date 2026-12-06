import 'package:material_ui/material_ui.dart';
import 'package:schoolcare/core/theme/app_colors.dart';
import 'package:schoolcare/features/guru/data/siswa_repository.dart';
import 'package:schoolcare/features/guru/models/siswa_kelas.dart';
import 'package:schoolcare/features/wali_kelas/data/models.dart';
import 'package:schoolcare/features/wali_kelas/widgets/status_selector.dart';
import 'package:schoolcare/shared/widgets/state_views.dart';
import 'package:schoolcare/shared/widgets/permukaan.dart';
import 'package:schoolcare/shared/widgets/status_badge.dart';
import 'package:schoolcare/shared/widgets/ticket_card.dart';

/// Absensi siswa untuk SATU jam pelajaran, diisi guru mapel yang mengajar jam itu.
///
/// Status awal tiap siswa: hasil absensi jam ini kalau sudah disimpan; kalau belum,
/// ikut absensi pagi wali kelas bila siswa tidak masuk sejak pagi, selain itu Hadir.
/// Ketuk ikon pesan (atau balon catatan) untuk menulis keterangan (mis. "izin ke UKS").
/// Mengubah status ke Izin/Sakit/Alpa langsung membuka lembar catatan (boleh ditutup tanpa mengisi).
class AbsensiSiswaJam extends StatefulWidget {
  const AbsensiSiswaJam({super.key, required this.jadwalId, required this.kelasId});

  final String jadwalId;
  final String kelasId;

  @override
  State<AbsensiSiswaJam> createState() => _AbsensiSiswaJamState();
}

class _AbsensiSiswaJamState extends State<AbsensiSiswaJam> {
  final _repo = SiswaRepository();
  late Future<DaftarSiswa> _future = _muat();

  /// Pilihan guru yang belum disimpan, per id siswa.
  final _status = <String, StatusAbsen>{};
  final _keterangan = <String, String?>{};
  bool _menyimpan = false;

  Future<DaftarSiswa> _muat() async {
    final d = await _repo.getSiswaJam(jadwalId: widget.jadwalId, kelasId: widget.kelasId);
    _status
      ..clear()
      ..addAll({for (final s in d.siswa) s.id: StatusAbsen.fromDb(s.statusAwal)});
    _keterangan
      ..clear()
      ..addAll({for (final s in d.siswa) s.id: s.keteranganJam});
    return d;
  }

  void _muatUlang() => setState(() => _future = _muat());

  void _semuaHadir() => setState(() {
        for (final id in _status.keys) {
          _status[id] = StatusAbsen.hadir;
        }
      });

  Future<void> _simpan(DaftarSiswa d) async {
    setState(() => _menyimpan = true);
    try {
      await _repo.simpanAbsensiJam(
        jadwalId: widget.jadwalId,
        baris: [
          for (final s in d.siswa)
            (siswaId: s.id, status: _status[s.id]!.dbValue, keterangan: _keterangan[s.id]),
        ],
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Absensi siswa jam ini tersimpan.')),
      );
      _muatUlang();
    } catch (e) {
      debugPrint('AbsensiSiswaJam: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal menyimpan absensi siswa. Coba lagi.')),
        );
      }
    } finally {
      if (mounted) setState(() => _menyimpan = false);
    }
  }

  Future<void> _ubahKeterangan(SiswaKelas s) async {
    final lama = _keterangan[s.id];
    final hasil = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => _CatatanSheet(nama: s.nama, keterangan: lama),
    );
    if (hasil == null || !mounted) return; // ditutup / Batal: tidak ada perubahan
    // Kolom kosong lalu disimpan = catatan dihapus.
    setState(() => _keterangan[s.id] = hasil.isEmpty ? null : hasil);
  }

  void _ubahStatus(SiswaKelas s, StatusAbsen v) {
    final sebelumnya = _status[s.id];
    setState(() => _status[s.id] = v);
    const perluCatatan = {StatusAbsen.izin, StatusAbsen.sakit, StatusAbsen.alpa};
    if (v != sebelumnya && perluCatatan.contains(v)) _ubahKeterangan(s);
  }

  @override
  Widget build(BuildContext context) {
    return AsyncView<DaftarSiswa>(
      future: _future,
      onRetry: _muatUlang,
      isEmpty: (d) => d.siswa.isEmpty,
      emptyMessage: 'Belum ada siswa di kelas ini.',
      builder: (context, d) => SoftCard(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
              child: Row(
                children: [
                  Expanded(child: _Ringkasan(status: _status.values)),
                  TextButton.icon(
                    onPressed: _menyimpan ? null : _semuaHadir,
                    icon: const Icon(Icons.done_all, size: 18),
                    label: const Text('Semua hadir'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                d.sudahDiabsen
                    ? 'Absensi jam ini sudah disimpan. Ubah lalu simpan lagi bila ada perubahan.'
                    : 'Belum diabsen. Status awal mengikuti absensi pagi wali kelas.',
                style: TextStyle(
                  fontSize: 11,
                  color: d.sudahDiabsen ? AppColors.textSecondary : AppColors.pink,
                ),
              ),
            ),
            const Divider(height: 1),
            for (final s in d.siswa) ...[
              _BarisSiswa(
                siswa: s,
                status: _status[s.id]!,
                keterangan: _keterangan[s.id],
                aktif: !_menyimpan,
                onStatus: (v) => _ubahStatus(s, v),
                onKeterangan: () => _ubahKeterangan(s),
              ),
              if (s != d.siswa.last) const Divider(height: 1, indent: 16, endIndent: 16),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: FilledButton.icon(
                onPressed: _menyimpan ? null : () => _simpan(d),
                icon: _menyimpan
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.save_outlined),
                label: Text(d.sudahDiabsen ? 'Simpan Perubahan' : 'Simpan Absensi Siswa'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Jumlah per status yang sedang dipilih, mis. "Hadir 9 · Sakit 1".
class _Ringkasan extends StatelessWidget {
  const _Ringkasan({required this.status});

  final Iterable<StatusAbsen> status;

  @override
  Widget build(BuildContext context) {
    final jumlah = <StatusAbsen, int>{};
    for (final s in status) {
      jumlah[s] = (jumlah[s] ?? 0) + 1;
    }
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final s in StatusAbsen.values)
          if ((jumlah[s] ?? 0) > 0)
            StatusPill(label: '${s.label} ${jumlah[s]}', gaya: StatusBadge.gayaOf(s.dbValue)),
      ],
    );
  }
}

class _BarisSiswa extends StatelessWidget {
  const _BarisSiswa({
    required this.siswa,
    required this.status,
    required this.keterangan,
    required this.aktif,
    required this.onStatus,
    required this.onKeterangan,
  });

  final SiswaKelas siswa;
  final StatusAbsen status;
  final String? keterangan;
  final bool aktif;
  final ValueChanged<StatusAbsen> onStatus;
  final VoidCallback onKeterangan;

  @override
  Widget build(BuildContext context) {
    final kecil = Theme.of(context).textTheme.bodySmall;
    final pagi = siswa.statusPagi == null ? 'belum diabsen' : StatusBadge.labelOf(siswa.statusPagi!);

    final ada = keterangan != null;

    return Padding(
      // Pemilih status (5 tombol) di bawah nama supaya tidak overflow di layar sempit.
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(siswa.nama, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                    Text('NIS ${siswa.nis} · Pagi: $pagi', style: kecil),
                    if (ada) ...[
                      const SizedBox(height: 6),
                      _BalonCatatan(teks: keterangan!, onTap: aktif ? onKeterangan : null),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: ada ? 'Ubah catatan' : 'Tambah catatan',
                onPressed: aktif ? onKeterangan : null,
                icon: _IkonPesan(ada: ada),
              ),
            ],
          ),
          const SizedBox(height: 6),
          StatusSelector(value: status, onChanged: onStatus, enabled: aktif),
        ],
      ),
    );
  }
}

/// Ikon pesan di lingkaran softPink. Sudah ada catatan: ikon penuh pink + titik oranye.
class _IkonPesan extends StatelessWidget {
  const _IkonPesan({required this.ada});

  final bool ada;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 36,
        height: 36,
        child: Stack(clipBehavior: Clip.none, children: [
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(color: AppColors.softPink, shape: BoxShape.circle),
            child: Icon(
              ada ? Icons.chat_bubble_rounded : Icons.chat_bubble_outline_rounded,
              size: 18,
              color: ada ? AppColors.pink : AppColors.black,
            ),
          ),
          if (ada)
            Positioned(
              top: 0,
              right: 0,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: AppColors.orange,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.white, width: 1.5),
                ),
              ),
            ),
        ]),
      );
}

/// Balon chat kecil softYellow (ekor di kiri atas) berisi keterangan. Ketuk untuk mengubah.
class _BalonCatatan extends StatelessWidget {
  const _BalonCatatan({required this.teks, this.onTap});

  final String teks;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    return Padding(
      padding: const EdgeInsets.only(top: 5), // ruang untuk ekor
      child: Stack(clipBehavior: Clip.none, children: [
        const Positioned(
          top: -5,
          left: 10,
          child: CustomPaint(size: Size(10, 6), painter: _EkorKecilPainter()),
        ),
        Material(
          color: AppColors.softYellow,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 5, 10, 6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.chat_bubble_rounded, size: 12, color: AppColors.black),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    teks,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.black),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class _EkorKecilPainter extends CustomPainter {
  const _EkorKecilPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height + 1)
      ..quadraticBezierTo(size.width * 0.15, 0, size.width * 0.35, 0)
      ..quadraticBezierTo(size.width * 0.6, size.height * 0.55, size.width, size.height + 1)
      ..close();
    canvas.drawPath(path, Paint()..color = AppColors.softYellow);
  }

  @override
  bool shouldRepaint(_EkorKecilPainter old) => false;
}

/// Lembar catatan: judul, chip cepat, kolom teks, tombol glossy "Simpan catatan" & "Batal".
/// Mengembalikan teks (boleh kosong) saat disimpan, atau null saat ditutup / Batal.
class _CatatanSheet extends StatefulWidget {
  const _CatatanSheet({required this.nama, required this.keterangan});

  final String nama;
  final String? keterangan;

  @override
  State<_CatatanSheet> createState() => _CatatanSheetState();
}

class _CatatanSheetState extends State<_CatatanSheet> {
  static const _cepat = ['Izin ke UKS', 'Dipanggil BK', 'Pulang lebih awal', 'Dispensasi lomba'];

  // Kolom diisi keterangan yang sudah ada; placeholder muncul hanya kalau kosong.
  late final _ctrl = TextEditingController(text: widget.keterangan);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _isiCepat(String teks) => _ctrl.value = TextEditingValue(
        text: teks,
        selection: TextSelection.collapsed(offset: teks.length),
      );

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder garis(double lebar) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.softPink, width: lebar),
        );

    return Permukaan.putih(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: AppColors.softPink, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Catatan untuk ${widget.nama}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.ink),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in _cepat)
                      ActionChip(
                        label: Text(c),
                        onPressed: () => _isiCepat(c),
                        backgroundColor: AppColors.softPink,
                        side: BorderSide.none,
                        shape: const StadiumBorder(),
                        labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.black),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _ctrl,
                  autofocus: true,
                  maxLines: 3,
                  maxLength: 200,
                  style: const TextStyle(fontSize: 14, color: AppColors.ink),
                  decoration: InputDecoration(
                    hintText: 'Tambah catatan...',
                    hintStyle: const TextStyle(color: AppColors.inkMuted),
                    filled: true,
                    fillColor: AppColors.white,
                    border: garis(1.5),
                    enabledBorder: garis(1.5),
                    focusedBorder: garis(2),
                  ),
                ),
                const SizedBox(height: 8),
                _TombolGlossy(
                  label: 'Simpan catatan',
                  onPressed: () => Navigator.pop(context, _ctrl.text.trim()),
                ),
                const SizedBox(height: 4),
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tombol utama glossy pink: tinggi 52, radius 16, kilau putih di atas, bayangan dalam di bawah.
class _TombolGlossy extends StatelessWidget {
  const _TombolGlossy({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    return Material(
      color: AppColors.pink,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: SizedBox(
          height: 52,
          child: Stack(children: [
            Positioned(
              top: 5,
              left: 14,
              right: 14,
              height: 6.5,
              child: DecoratedBox(
                decoration: BoxDecoration(color: AppColors.kilau, borderRadius: BorderRadius.circular(4)),
              ),
            ),
            const Positioned(left: 0, right: 0, bottom: 0, height: 5, child: ColoredBox(color: AppColors.bayanganDalam)),
            Center(
              child: Text(
                label,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.white),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
