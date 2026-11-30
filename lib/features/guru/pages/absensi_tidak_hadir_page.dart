import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schoolcare/core/theme/app_colors.dart';
import 'package:schoolcare/features/guru/data/guru_repository.dart';
import 'package:schoolcare/features/guru/models/jadwal.dart';
import 'package:schoolcare/shared/widgets/permukaan.dart';
import 'package:schoolcare/shared/widgets/status_badge.dart';

/// Alur Tidak Hadir (tanpa foto bukti): keterangan → surat (opsional)
/// → kelas ini bagaimana? digantikan guru lain / belajar mandiri.
class AbsensiTidakHadirPage extends StatefulWidget {
  const AbsensiTidakHadirPage({super.key, required this.jadwal});

  final Jadwal jadwal;

  @override
  State<AbsensiTidakHadirPage> createState() => _AbsensiTidakHadirPageState();
}

class _AbsensiTidakHadirPageState extends State<AbsensiTidakHadirPage> {
  final _repo = GuruRepository();
  late Future<List<GuruSingkat>> _daftarGuru = _repo.getGuruPengganti(widget.jadwal);

  // Kalau sedang mengubah absensi Tidak Hadir, isi dengan data lama.
  late final bool _lama = widget.jadwal.sudahDiabsen && !widget.jadwal.hadir;
  late final _keterangan = TextEditingController(text: _lama ? widget.jadwal.keterangan : null);
  /// true = digantikan guru lain; false = belajar mandiri
  late bool _adaPengganti = !_lama || widget.jadwal.guruPenggantiId != null;
  late String? _penggantiId = _lama ? widget.jadwal.guruPenggantiId : null;
  late final _instruksi = TextEditingController(
    text: _lama && widget.jadwal.statusKelas == 'belajar_mandiri' ? widget.jadwal.beritaAcara : null,
  );
  late bool _adaSuratLama = _lama && widget.jadwal.suratPath != null;

  PlatformFile? _surat;
  bool _menyimpan = false;

  bool get _ubah => widget.jadwal.sudahDiabsen;

  @override
  void dispose() {
    _keterangan.dispose();
    _instruksi.dispose();
    super.dispose();
  }

  Future<void> _pilihSurat() async {
    final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png']);
    if (files.isNotEmpty) setState(() => _surat = files.first);
  }

  Future<void> _simpan() async {
    setState(() => _menyimpan = true);
    try {
      final path = _surat?.path;
      final status = await _repo.absenTidakHadir(
        jadwal: widget.jadwal,
        bukti: null, // tidak hadir tidak perlu foto bukti
        keterangan: _keterangan.text.trim(),
        surat: path == null ? null : File(path),
        namaSurat: _surat?.name,
        hapusSurat: _surat == null && !_adaSuratLama,
        guruPenggantiId: _adaPengganti ? _penggantiId : null,
        instruksiMandiri: _adaPengganti ? null : _instruksi.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${_ubah ? 'Perubahan absensi tersimpan' : 'Absensi tersimpan'}. '
            'Status kelas: ${StatusBadge.labelOf(status)}.',
          ),
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      debugPrint('AbsensiTidakHadirPage: $e');
      if (mounted) {
        final pesan = e.toString().replaceFirst('Exception: ', '');
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menyimpan: $pesan')));
      }
    } finally {
      if (mounted) setState(() => _menyimpan = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bisaSimpan =
        _keterangan.text.trim().isNotEmpty &&
        (_adaPengganti ? _penggantiId != null : _instruksi.text.trim().isNotEmpty) &&
        !_menyimpan;

    return Scaffold(
      appBar: AppBar(title: Text('${_ubah ? 'Ubah: ' : ''}Tidak Hadir • Kelas ${widget.jadwal.namaKelas}')),
      body: LembarPutih(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          children: [
            const _Langkah('1. Keterangan tidak hadir'),
            TextField(
              controller: _keterangan,
              maxLines: 3,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(hintText: 'Contoh: sakit, dinas luar, keperluan keluarga'),
            ),
            const SizedBox(height: 24),
            const _Langkah('2. Surat izin / surat dokter (opsional)'),
            if (_surat == null && _adaSuratLama) ...[
              ListTile(
                contentPadding: const EdgeInsets.only(left: 12),
                tileColor: AppColors.softYellow,
                textColor: AppColors.black,
                iconColor: AppColors.black,
                titleTextStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.black),
                subtitleTextStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.black),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: const Icon(Icons.description_outlined),
                title: Text(widget.jadwal.suratPath!.split('/').last, overflow: TextOverflow.ellipsis),
                subtitle: const Text('Surat yang sudah diunggah'),
                trailing: IconButton(
                  tooltip: 'Hapus surat',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _adaSuratLama = false),
                ),
              ),
              const SizedBox(height: 8),
            ],
            OutlinedButton.icon(
              icon: const Icon(Icons.attach_file),
              label: Text(
                _surat?.name ?? (_adaSuratLama ? 'Ganti Surat' : 'Unggah Surat'),
                overflow: TextOverflow.ellipsis,
              ),
              onPressed: _pilihSurat,
            ),
            if (_surat != null)
              TextButton(onPressed: () => setState(() => _surat = null), child: const Text('Batal unggah surat ini')),
            const SizedBox(height: 16),
            const _Langkah('3. Kelas ini bagaimana?'),
            _Pilihan(
              ikon: Icons.swap_horiz,
              judul: 'Digantikan guru lain',
              keterangan: 'Pilih guru yang menggantikan Anda di jam ini.',
              dipilih: _adaPengganti,
              onTap: () => setState(() => _adaPengganti = true),
            ),
            _Pilihan(
              ikon: Icons.menu_book_outlined,
              judul: 'Belajar mandiri',
              keterangan: 'Tanpa guru pengganti. Siswa mengerjakan instruksi dari Anda.',
              dipilih: !_adaPengganti,
              onTap: () => setState(() => _adaPengganti = false),
            ),
            const SizedBox(height: 8),
            if (_adaPengganti)
              FutureBuilder<List<GuruSingkat>>(
                future: _daftarGuru,
                builder: (context, snap) {
                  if (snap.hasError) {
                    return TextButton(
                      onPressed: () => setState(() {
                        _daftarGuru = _repo.getGuruPengganti(widget.jadwal);
                      }),
                      child: const Text('Gagal memuat daftar guru. Coba lagi'),
                    );
                  }
                  if (!snap.hasData) return const LinearProgressIndicator();
                  final daftar = snap.data!;
                  return DropdownButtonFormField<String>(
                    // pengganti lama mungkin sudah tidak aktif → jangan dipilih otomatis
                    initialValue: daftar.any((g) => g.id == _penggantiId) ? _penggantiId : null,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Pilih guru pengganti'),
                    items: [
                      for (final g in daftar)
                        DropdownMenuItem(
                          value: g.id,
                          child: Text(
                            g.sibuk ? '${g.nama} (sedang mengajar)' : g.nama,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _penggantiId = v),
                  );
                },
              ),
            if (!_adaPengganti)
              TextField(
                controller: _instruksi,
                minLines: 3,
                maxLines: 6,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Instruksi belajar mandiri untuk siswa',
                  hintText: 'Contoh: kerjakan LKS hal. 12–13 no. 1–10, dikumpulkan ke ketua kelas.',
                  alignLabelWithHint: true,
                ),
              ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(color: AppColors.softYellow, borderRadius: BorderRadius.circular(14)),
              child: Row(
                children: [
                  const Expanded(child: Text(
                    'Status kelas akan menjadi',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.black),
                  )),
                  StatusBadge(_adaPengganti ? 'digantikan' : 'belajar_mandiri'),
                ],
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: bisaSimpan ? _simpan : null,
              child: _menyimpan
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(_ubah ? 'Simpan Perubahan' : 'Simpan Absensi'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Judul langkah form (Bold 15).
class _Langkah extends StatelessWidget {
  const _Langkah(this.teks);

  final String teks;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      teks,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.ink),
    ),
  );
}

/// Satu pilihan tindak lanjut kelas (kartu yang bisa diketuk).
class _Pilihan extends StatelessWidget {
  const _Pilihan({
    required this.ikon,
    required this.judul,
    required this.keterangan,
    required this.dipilih,
    required this.onTap,
  });

  final IconData ikon;
  final String judul;
  final String keterangan;
  final bool dipilih;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: dipilih ? AppColors.softYellow : AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: dipilih ? AppColors.pink : AppColors.inkMuted.withValues(alpha: 0.3),
          width: dipilih ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(ikon, color: AppColors.ink),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(judul, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.ink)),
                    Text(keterangan, style: const TextStyle(fontSize: 12, color: AppColors.inkMuted)),
                  ],
                ),
              ),
              Icon(
                dipilih ? Icons.radio_button_checked : Icons.radio_button_off,
                color: dipilih ? AppColors.pink : AppColors.inkMuted,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
