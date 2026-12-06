import 'package:material_ui/material_ui.dart';
import 'package:schoolcare/core/theme/app_colors.dart';
import 'package:schoolcare/core/utils/fmt.dart';
import 'package:schoolcare/features/guru/data/tugas_repository.dart';
import 'package:schoolcare/features/guru/models/tugas.dart';
import 'package:schoolcare/shared/widgets/permukaan.dart';
import 'package:schoolcare/shared/widgets/state_views.dart';

/// Form tambah / ubah tugas atau ulangan (harian / UTS / UAS).
/// Kembali dengan `true` kalau tersimpan.
class TugasFormPage extends StatefulWidget {
  const TugasFormPage({super.key, this.tugas});

  /// null = tugas baru
  final TugasGuru? tugas;

  @override
  State<TugasFormPage> createState() => _TugasFormPageState();
}

class _TugasFormPageState extends State<TugasFormPage> {
  final _repo = TugasRepository();
  late final _judul = TextEditingController(text: widget.tugas?.judul);
  late final _deskripsi = TextEditingController(text: widget.tugas?.deskripsi);
  late Future<List<KelasMapel>> _pilihan = _muatPilihan();

  late String? _kunci = widget.tugas?.kelasMapel.kunci;
  late DateTime _tenggat = widget.tugas?.tenggat ?? _besokJam20();
  late String _jenis = widget.tugas?.jenis ?? JenisPenilaian.tugas;
  bool _menyimpan = false;

  bool get _ubah => widget.tugas != null;
  bool get _ulangan => _jenis != JenisPenilaian.tugas;

  /// Pindah antara tugas ↔ ulangan hanya saat membuat baru (tabelnya berbeda).
  void _pilihUlangan(bool ulangan) => setState(() {
        _jenis = ulangan ? JenisPenilaian.ulanganHarian : JenisPenilaian.tugas;
      });

  static DateTime _besokJam20() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day + 1, 20);
  }

  Future<List<KelasMapel>> _muatPilihan() async {
    final list = await _repo.getKelasMapel();
    // saat mengubah, kelas/mapel tugas lama tetap ada di pilihan walau jadwalnya sudah berubah
    final lama = widget.tugas?.kelasMapel;
    if (lama != null && !list.any((k) => k.kunci == lama.kunci)) list.insert(0, lama);
    return list;
  }

  @override
  void dispose() {
    _judul.dispose();
    _deskripsi.dispose();
    super.dispose();
  }

  Future<void> _pilihTanggal() async {
    final sekarang = DateTime.now();
    final tgl = await showDatePicker(
      context: context,
      initialDate: _tenggat,
      firstDate: _tenggat.isBefore(sekarang) ? _tenggat : sekarang,
      lastDate: sekarang.add(const Duration(days: 365)),
    );
    if (tgl == null || !mounted) return;
    if (_ulangan) {
      setState(() => _tenggat = DateTime(tgl.year, tgl.month, tgl.day));
      return;
    }
    final jam = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_tenggat));
    setState(() {
      final j = jam ?? TimeOfDay.fromDateTime(_tenggat);
      _tenggat = DateTime(tgl.year, tgl.month, tgl.day, j.hour, j.minute);
    });
  }

  Future<void> _simpan(List<KelasMapel> pilihan) async {
    setState(() => _menyimpan = true);
    try {
      await _repo.simpanTugas(
        id: widget.tugas?.id,
        jenis: _jenis,
        kelasMapel: pilihan.firstWhere((k) => k.kunci == _kunci),
        judul: _judul.text.trim(),
        deskripsi: _deskripsi.text.trim(),
        tenggat: _tenggat,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('${JenisPenilaian.label(_jenis)} ${_ubah ? 'diperbarui' : 'ditambahkan'}.')));
      Navigator.pop(context, true);
    } catch (e) {
      debugPrint('TugasFormPage: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gagal menyimpan.')));
      }
    } finally {
      if (mounted) setState(() => _menyimpan = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${_ubah ? 'Ubah' : 'Tambah'} ${_ulangan ? 'Ulangan' : 'Tugas'}')),
      body: LembarPutih(
        child: AsyncView<List<KelasMapel>>(
          future: _pilihan,
          onRetry: () => setState(() {
            _pilihan = _muatPilihan();
          }),
          isEmpty: (list) => list.isEmpty,
          emptyMessage: 'Anda belum punya jadwal mengajar di semester ini, jadi belum bisa membuat tugas atau ulangan.',
          builder: (context, pilihan) {
            final bisaSimpan = _kunci != null && _judul.text.trim().isNotEmpty && !_menyimpan;
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              children: [
                // ---- jenis: tugas / ulangan (harian, UTS, UAS)
                if (!_ubah) ...[
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Tugas'), icon: Icon(Icons.assignment_outlined)),
                      ButtonSegment(value: true, label: Text('Ulangan'), icon: Icon(Icons.quiz_outlined)),
                    ],
                    selected: {_ulangan},
                    onSelectionChanged: (v) => _pilihUlangan(v.first),
                  ),
                  const SizedBox(height: 12),
                ],
                if (_ulangan) ...[
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final j in JenisPenilaian.ulangan)
                        ChoiceChip(
                          label: Text(JenisPenilaian.label(j)),
                          selected: _jenis == j,
                          onSelected: (_) => setState(() => _jenis = j),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ] else if (!_ubah)
                  const SizedBox(height: 4),
                DropdownButtonFormField<String>(
                  initialValue: pilihan.any((k) => k.kunci == _kunci) ? _kunci : null,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Kelas & mata pelajaran'),
                  items: [
                    for (final k in pilihan)
                      DropdownMenuItem(
                        value: k.kunci,
                        child: Text(k.label, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => setState(() => _kunci = v),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _judul,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: _ulangan ? 'Judul ulangan' : 'Judul tugas',
                    hintText: _ulangan ? 'Contoh: Ulangan Bab 1 Bilangan Bulat' : null,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _deskripsi,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: _ulangan ? 'Materi (opsional)' : 'Petunjuk (opsional)',
                    hintText: _ulangan
                        ? 'Contoh: Bab 1 – Bab 2, pelajari latihan soal hal. 30'
                        : 'Contoh: kerjakan buku paket hal. 25 no. 1–10',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: RoundedRectangleBorder(
                    side: const BorderSide(color: AppColors.softPink, width: 1.5),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: const Icon(Icons.event_outlined),
                  title: Text(_ulangan ? 'Tanggal ulangan' : 'Deadline'),
                  subtitle: Text(_ulangan ? Fmt.hari(_tenggat) : Fmt.waktu(_tenggat)),
                  trailing: const Icon(Icons.edit_calendar_outlined, color: AppColors.pink),
                  onTap: _pilihTanggal,
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: bisaSimpan ? () => _simpan(pilihan) : null,
                  child: _menyimpan
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(_ubah ? 'Simpan Perubahan' : 'Tambah ${_ulangan ? 'Ulangan' : 'Tugas'}'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
