import 'package:material_ui/material_ui.dart';
import 'package:schoolcare/core/theme/app_colors.dart';
import 'package:schoolcare/core/utils/fmt.dart';
import 'package:schoolcare/features/guru/data/tugas_repository.dart';
import 'package:schoolcare/features/guru/models/tugas.dart';
import 'package:schoolcare/features/guru/widgets/pilih_mapel_kelas.dart';
import 'package:schoolcare/shared/widgets/permukaan.dart';
import 'package:schoolcare/shared/widgets/state_views.dart';

/// Form tambah / ubah tugas, ulangan (harian / UTS / UAS), atau pengumuman kelas.
/// Kembali dengan `true` kalau tersimpan.
class TugasFormPage extends StatefulWidget {
  const TugasFormPage({super.key, this.tugas, this.kelompokAwal = KelompokTugas.tugas});

  /// null = item baru
  final TugasGuru? tugas;

  /// Untuk item baru: kelompok yang langsung terpilih (dari halaman yang sedang dibuka).
  final KelompokTugas kelompokAwal;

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
  late String _jenis = widget.tugas?.jenis ?? widget.kelompokAwal.jenisAwal;

  /// Pengumuman: tanggal "diperlukan pada" (opsional).
  late DateTime? _diperlukan = widget.tugas?.diperlukanPada;
  bool _menyimpan = false;

  bool get _ubah => widget.tugas != null;
  KelompokTugas get _kelompok => KelompokTugas.dari(_jenis);

  static DateTime _besokJam20() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day + 1, 20);
  }

  static DateTime _besok() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day + 1);
  }

  Future<List<KelasMapel>> _muatPilihan() async {
    final list = await _repo.getKelasMapel();
    // saat mengubah, kelas/mapel lama tetap ada di pilihan walau jadwalnya sudah berubah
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

  /// Tugas: tanggal + jam deadline. Ulangan: tanggal saja.
  Future<void> _pilihTanggal() async {
    final sekarang = DateTime.now();
    final tgl = await showDatePicker(
      context: context,
      initialDate: _tenggat,
      firstDate: _tenggat.isBefore(sekarang) ? _tenggat : sekarang,
      lastDate: sekarang.add(const Duration(days: 365)),
    );
    if (tgl == null || !mounted) return;
    if (_kelompok == KelompokTugas.ulangan) {
      setState(() => _tenggat = DateTime(tgl.year, tgl.month, tgl.day));
      return;
    }
    final jam = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_tenggat));
    setState(() {
      final j = jam ?? TimeOfDay.fromDateTime(_tenggat);
      _tenggat = DateTime(tgl.year, tgl.month, tgl.day, j.hour, j.minute);
    });
  }

  /// Pengumuman: pilih tanggal "diperlukan pada".
  Future<void> _pilihDiperlukan() async {
    final sekarang = DateTime.now();
    final awal = _diperlukan ?? _besok();
    final tgl = await showDatePicker(
      context: context,
      initialDate: awal,
      firstDate: awal.isBefore(sekarang) ? awal : sekarang,
      lastDate: sekarang.add(const Duration(days: 365)),
    );
    if (tgl != null && mounted) setState(() => _diperlukan = tgl);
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
        diperlukanPada: _diperlukan,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${JenisPenilaian.label(_jenis)} ${_ubah ? 'diperbarui' : 'ditambahkan'}.')),
      );
      Navigator.pop(context, true);
    } catch (e) {
      debugPrint('TugasFormPage: $e');
      if (mounted) {
        final tabelBelumAda = e.toString().contains('pengumuman_kelas');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tabelBelumAda
                  ? 'Gagal menyimpan: fitur pengumuman belum aktif (tabel pengumuman_kelas belum dibuat Backend).'
                  : 'Gagal menyimpan.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _menyimpan = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kelompok = _kelompok;
    final nama = kelompok.label;

    return Scaffold(
      appBar: AppBar(title: Text('${_ubah ? 'Ubah' : 'Tambah'} $nama')),
      body: LembarPutih(
        child: AsyncView<List<KelasMapel>>(
          future: _pilihan,
          onRetry: () => setState(() {
            _pilihan = _muatPilihan();
          }),
          isEmpty: (list) => list.isEmpty,
          emptyMessage: 'Anda belum punya jadwal mengajar di semester ini, jadi belum bisa membuat tugas, '
              'ulangan, atau pengumuman.',
          builder: (context, pilihan) {
            final bisaSimpan = _kunci != null &&
                _judul.text.trim().isNotEmpty &&
                // isi pengumuman wajib; petunjuk tugas & materi ulangan opsional
                (kelompok != KelompokTugas.pengumuman || _deskripsi.text.trim().isNotEmpty) &&
                !_menyimpan;

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              children: [
                // ---- kelompok: tugas / ulangan / pengumuman (hanya saat membuat baru)
                if (!_ubah) ...[
                  SegmentedButton<KelompokTugas>(
                    segments: const [
                      ButtonSegment(value: KelompokTugas.tugas, label: Text('Tugas')),
                      ButtonSegment(value: KelompokTugas.ulangan, label: Text('Ulangan')),
                      ButtonSegment(value: KelompokTugas.pengumuman, label: Text('Pengumuman')),
                    ],
                    selected: {kelompok},
                    showSelectedIcon: false,
                    onSelectionChanged: (v) => setState(() => _jenis = v.first.jenisAwal),
                  ),
                  const SizedBox(height: 12),
                ],
                // ---- jenis ulangan
                if (kelompok == KelompokTugas.ulangan) ...[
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

                PilihMapelKelas(
                  pilihan: pilihan,
                  kunci: _kunci,
                  onChanged: (km) => setState(() => _kunci = km?.kunci),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _judul,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: switch (kelompok) {
                      KelompokTugas.tugas => 'Judul tugas',
                      KelompokTugas.ulangan => 'Judul ulangan',
                      KelompokTugas.pengumuman => 'Judul pengumuman',
                    },
                    hintText: switch (kelompok) {
                      KelompokTugas.tugas => null,
                      KelompokTugas.ulangan => 'Contoh: Ulangan Bab 1 Bilangan Bulat',
                      KelompokTugas.pengumuman => 'Contoh: Membawa baju putih',
                    },
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _deskripsi,
                  maxLines: 4,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: switch (kelompok) {
                      KelompokTugas.tugas => 'Petunjuk (opsional)',
                      KelompokTugas.ulangan => 'Materi (opsional)',
                      KelompokTugas.pengumuman => 'Isi pengumuman',
                    },
                    hintText: switch (kelompok) {
                      KelompokTugas.tugas => 'Contoh: kerjakan buku paket hal. 25 no. 1–10',
                      KelompokTugas.ulangan => 'Contoh: Bab 1 – Bab 2, pelajari latihan soal hal. 30',
                      KelompokTugas.pengumuman => 'Contoh: Siswa membawa baju putih bekas untuk praktik melukis.',
                    },
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 16),

                // ---- tanggal
                if (kelompok == KelompokTugas.pengumuman)
                  _kotakTanggal(
                    judul: 'Diperlukan pada (opsional)',
                    isi: _diperlukan == null ? 'Tidak ada tanggal' : Fmt.hari(_diperlukan!),
                    onTap: _pilihDiperlukan,
                    trailing: _diperlukan == null
                        ? const Icon(Icons.edit_calendar_outlined, color: AppColors.pink)
                        : IconButton(
                            tooltip: 'Hapus tanggal',
                            icon: const Icon(Icons.close, color: AppColors.pink),
                            onPressed: () => setState(() => _diperlukan = null),
                          ),
                  )
                else
                  _kotakTanggal(
                    judul: kelompok == KelompokTugas.ulangan ? 'Tanggal ulangan' : 'Deadline',
                    isi: kelompok == KelompokTugas.ulangan ? Fmt.hari(_tenggat) : Fmt.waktu(_tenggat),
                    onTap: _pilihTanggal,
                    trailing: const Icon(Icons.edit_calendar_outlined, color: AppColors.pink),
                  ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: bisaSimpan ? () => _simpan(pilihan) : null,
                  child: _menyimpan
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(_ubah ? 'Simpan Perubahan' : 'Tambah $nama'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _kotakTanggal({
    required String judul,
    required String isi,
    required VoidCallback onTap,
    required Widget trailing,
  }) =>
      ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14),
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: AppColors.softPink, width: 1.5),
          borderRadius: BorderRadius.circular(14),
        ),
        leading: const Icon(Icons.event_outlined),
        title: Text(judul),
        subtitle: Text(isi),
        trailing: trailing,
        onTap: onTap,
      );
}
