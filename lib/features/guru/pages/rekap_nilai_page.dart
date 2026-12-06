import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schoolcare/core/theme/app_colors.dart';
import 'package:schoolcare/features/guru/data/rekap_nilai_repository.dart';
import 'package:schoolcare/features/guru/models/rekap_nilai.dart';
import 'package:schoolcare/features/guru/models/tugas.dart';
import 'package:schoolcare/shared/widgets/permukaan.dart';
import 'package:schoolcare/shared/widgets/section_header.dart';
import 'package:schoolcare/shared/widgets/state_views.dart';
import 'package:schoolcare/shared/widgets/ticket_card.dart';

/// Tab Rekap Nilai: per kelas & mapel, tampilkan nilai tugas/ulangan tiap siswa sebagai
/// acuan, lalu guru mengisi NILAI FINAL (dihitung di luar aplikasi).
/// Nilai final inilah yang dipakai wali kelas di rapor.
class RekapNilaiPage extends StatefulWidget {
  const RekapNilaiPage({super.key});

  @override
  State<RekapNilaiPage> createState() => _RekapNilaiPageState();
}

class _RekapNilaiPageState extends State<RekapNilaiPage> {
  final _repo = RekapNilaiRepository();
  late Future<List<KelasMapel>> _pilihan = _muatPilihan();

  KelasMapel? _km;
  RekapNilai? _rekap; // null = sedang dimuat
  bool _gagal = false;
  bool _menyimpan = false;
  final _kolom = <String, TextEditingController>{};

  @override
  void dispose() {
    for (final c in _kolom.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<List<KelasMapel>> _muatPilihan() async {
    final list = await _repo.getKelasMapel();
    if (list.isNotEmpty && mounted) _muatRekap(list.first);
    return list;
  }

  Future<void> _muatRekap(KelasMapel km) async {
    setState(() {
      _km = km;
      _rekap = null;
      _gagal = false;
    });
    try {
      final rekap = await _repo.getRekap(km);
      if (!mounted || _km?.kunci != km.kunci) return;
      for (final c in _kolom.values) {
        c.dispose();
      }
      _kolom
        ..clear()
        ..addAll({for (final s in rekap.siswa) s.siswaId: TextEditingController(text: _teks(s.nilaiAkhir))});
      setState(() => _rekap = rekap);
    } catch (e) {
      debugPrint('RekapNilaiPage: $e');
      if (mounted) setState(() => _gagal = true);
    }
  }

  static String _teks(double? n) => n == null ? '' : (n == n.roundToDouble() ? n.toInt().toString() : n.toString());

  /// null = kolom kosong; NaN = isian tidak valid
  static double? _baca(String teks) {
    final t = teks.trim().replaceAll(',', '.');
    if (t.isEmpty) return null;
    final n = double.tryParse(t);
    return (n == null || n < 0 || n > 100) ? double.nan : n;
  }

  /// true kalau ada nilai yang diketik tapi belum disimpan.
  bool get _adaPerubahan {
    final r = _rekap;
    if (r == null) return false;
    // NaN (isian tidak valid) selalu dianggap berubah.
    return r.siswa.any((s) => _baca(_kolom[s.siswaId]?.text ?? '') != s.nilaiAkhir);
  }

  Future<void> _gantiKelas(KelasMapel km) async {
    if (km.kunci == _km?.kunci) return;
    if (_adaPerubahan) {
      final lanjut = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Nilai belum disimpan'),
          content: const Text('Perubahan nilai final di kelas ini akan hilang kalau Anda pindah. Lanjutkan?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Pindah')),
          ],
        ),
      );
      if (lanjut != true || !mounted) return;
    }
    _muatRekap(km);
  }

  Future<void> _simpan() async {
    final rekap = _rekap!;
    final nilaiBaru = <String, double?>{};
    for (final s in rekap.siswa) {
      final n = _baca(_kolom[s.siswaId]!.text);
      if (n != null && n.isNaN) {
        _pesan('Nilai final ${s.nama} harus angka 0–100.');
        return;
      }
      nilaiBaru[s.siswaId] = n;
    }

    setState(() => _menyimpan = true);
    try {
      await _repo.simpanNilaiAkhir(_km!, rekap.siswa, nilaiBaru);
      _pesan('Nilai final tersimpan.');
      await _muatRekap(_km!);
    } catch (e) {
      debugPrint('RekapNilaiPage simpan: $e');
      _pesan('Gagal menyimpan nilai final.');
    } finally {
      if (mounted) setState(() => _menyimpan = false);
    }
  }

  void _pesan(String teks) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(teks)));
  }

  @override
  Widget build(BuildContext context) {
    final rekap = _rekap;
    final bisaSimpan = rekap != null && rekap.siswa.isNotEmpty && rekap.nilaiAkhirAktif;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Rekap Nilai'),
        actions: [
          if (_km != null)
            IconButton(tooltip: 'Muat ulang', icon: const Icon(Icons.refresh), onPressed: () => _muatRekap(_km!)),
        ],
      ),
      bottomNavigationBar: !bisaSimpan
          ? null
          : BilahBawahPutih(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                child: FilledButton(
                  onPressed: _menyimpan ? null : _simpan,
                  child: _menyimpan
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Simpan Nilai Final'),
                ),
              ),
            ),
      body: LembarPutih(
        child: AsyncView<List<KelasMapel>>(
          future: _pilihan,
          onRetry: () => setState(() {
            _pilihan = _muatPilihan();
          }),
          isEmpty: (list) => list.isEmpty,
          emptyMessage: 'Anda belum punya jadwal mengajar di semester ini.',
          emptyIcon: Icons.grading_outlined,
          builder: (context, pilihan) => ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            children: [
              DropdownButtonFormField<String>(
                // key: kalau pindah kelas dibatalkan, pilihan kembali ke kelas yang sedang tampil
                key: ValueKey(_km?.kunci),
                initialValue: _km?.kunci ?? pilihan.first.kunci,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Kelas & mata pelajaran'),
                items: [
                  for (final k in pilihan)
                    DropdownMenuItem(value: k.kunci, child: Text(k.label, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) {
                  final km = pilihan.where((k) => k.kunci == v).firstOrNull;
                  if (km != null) _gantiKelas(km);
                },
              ),
              const SizedBox(height: 8),
              Text(
                'Nilai tugas & ulangan di bawah hanya acuan. Hitung nilai final sesuai bobot sekolah, '
                'lalu isi di kolom kanan (0–100). Nilai final dipakai wali kelas di rapor.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11, color: AppColors.textSecondary),
              ),
              SectionHeader(rekap == null ? 'Nilai Siswa' : 'Nilai Siswa (${rekap.terisi}/${rekap.siswa.length} final)'),
              ..._isi(rekap),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _isi(RekapNilai? rekap) {
    if (_gagal) return [ErrorView(onRetry: () => _muatRekap(_km!))];
    if (rekap == null) return const [Padding(padding: EdgeInsets.all(32), child: LoadingView())];
    if (rekap.siswa.isEmpty) return const [EmptyState(message: 'Belum ada siswa di kelas ini.')];

    return [
      if (!rekap.nilaiAkhirAktif)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            'Nilai final belum bisa disimpan: tabel nilai_akhir belum dibuat Backend.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.pink, fontWeight: FontWeight.w700),
          ),
        ),
      SoftCard(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            for (final s in rekap.siswa) ...[
              ListTile(
                isThreeLine: true,
                title: Text(s.nama),
                subtitle: Text(
                  'NIS ${s.nis}\n${s.ringkasan}',
                  style: const TextStyle(fontSize: 11, color: AppColors.inkMuted),
                ),
                trailing: SizedBox(
                  width: 72,
                  child: TextField(
                    controller: _kolom[s.siswaId],
                    enabled: rekap.nilaiAkhirAktif,
                    textAlign: TextAlign.center,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink),
                    decoration: const InputDecoration(
                      labelText: 'Final',
                      hintText: '–',
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                    ),
                  ),
                ),
              ),
              if (s != rekap.siswa.last) const Divider(height: 1, indent: 16, endIndent: 16),
            ],
          ],
        ),
      ),
    ];
  }
}
