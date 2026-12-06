import 'package:material_ui/material_ui.dart';
import 'package:schoolcare/core/theme/app_colors.dart';
import 'package:schoolcare/features/guru/data/siswa_repository.dart';
import 'package:schoolcare/features/guru/models/siswa_kelas.dart';
import 'package:schoolcare/features/wali_kelas/data/models.dart';
import 'package:schoolcare/features/wali_kelas/widgets/status_selector.dart';
import 'package:schoolcare/shared/widgets/state_views.dart';
import 'package:schoolcare/shared/widgets/status_badge.dart';
import 'package:schoolcare/shared/widgets/ticket_card.dart';

/// Absensi siswa untuk SATU jam pelajaran, diisi guru mapel yang mengajar jam itu.
///
/// Status awal tiap siswa: hasil absensi jam ini kalau sudah disimpan; kalau belum,
/// ikut absensi pagi wali kelas bila siswa tidak masuk sejak pagi, selain itu Hadir.
/// Ketuk ikon catatan untuk menulis keterangan (mis. "izin ke UKS").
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
    final ctrl = TextEditingController(text: _keterangan[s.id]);
    final hasil = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Keterangan • ${s.nama}'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 3,
          maxLength: 200,
          decoration: const InputDecoration(hintText: 'Mis. izin ke UKS, dipanggil BK, pulang lebih awal'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, ctrl.text.trim()), child: const Text('Pakai')),
        ],
      ),
    );
    ctrl.dispose();
    if (hasil != null && mounted) setState(() => _keterangan[s.id] = hasil.isEmpty ? null : hasil);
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
                onStatus: (v) => setState(() => _status[s.id] = v),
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
                    if (keterangan != null)
                      Text(keterangan!, style: kecil?.copyWith(color: AppColors.pink, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              IconButton(
                tooltip: keterangan == null ? 'Tambah keterangan' : 'Ubah keterangan',
                onPressed: aktif ? onKeterangan : null,
                icon: Icon(keterangan == null ? Icons.edit_note : Icons.sticky_note_2_outlined, size: 22),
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
