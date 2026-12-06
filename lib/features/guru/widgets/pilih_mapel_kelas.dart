import 'package:material_ui/material_ui.dart';
import 'package:schoolcare/features/guru/models/tugas.dart';

/// Pilihan kelas & mata pelajaran dalam dua langkah: pilih MAPEL dulu, lalu KELAS.
/// Nama mapel yang panjang tidak lagi memotong nama kelas.
///
/// [onChanged] dipanggil dengan kombinasi yang dipilih, atau null kalau kelasnya belum dipilih.
/// Kalau sebuah mapel hanya diajar di satu kelas, kelasnya terpilih otomatis.
class PilihMapelKelas extends StatefulWidget {
  const PilihMapelKelas({
    super.key,
    required this.pilihan,
    required this.kunci,
    required this.onChanged,
    this.pilihKelasPertama = false,
  });

  final List<KelasMapel> pilihan;

  /// [KelasMapel.kunci] yang sedang terpilih (null = belum ada).
  final String? kunci;
  final ValueChanged<KelasMapel?> onChanged;

  /// true = saat mapel diganti, kelas pertama langsung terpilih (dipakai di Rekap Nilai).
  final bool pilihKelasPertama;

  @override
  State<PilihMapelKelas> createState() => _PilihMapelKelasState();
}

class _PilihMapelKelasState extends State<PilihMapelKelas> {
  late String? _mapelId = _awalMapel();

  @override
  void initState() {
    super.initState();
    // Belum ada yang terpilih, tapi mapelnya sudah pasti dan kelasnya hanya satu → pilih otomatis.
    if (widget.kunci == null && _mapelId != null) {
      final kelas = _kelasUntuk(_mapelId);
      if (kelas.length == 1 || (widget.pilihKelasPertama && kelas.isNotEmpty)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onChanged(kelas.first);
        });
      }
    }
  }

  String? _awalMapel() {
    final terpilih = widget.pilihan.where((k) => k.kunci == widget.kunci).firstOrNull;
    if (terpilih != null) return terpilih.mapelId;
    // hanya satu mapel → langsung terpilih
    final mapel = {for (final k in widget.pilihan) k.mapelId};
    return mapel.length == 1 ? mapel.first : null;
  }

  List<KelasMapel> _kelasUntuk(String? mapelId) =>
      widget.pilihan.where((k) => k.mapelId == mapelId).toList()..sort((a, b) => a.namaKelas.compareTo(b.namaKelas));

  void _gantiMapel(String? mapelId) {
    setState(() => _mapelId = mapelId);
    final kelas = _kelasUntuk(mapelId);
    if (kelas.length == 1 || (widget.pilihKelasPertama && kelas.isNotEmpty)) {
      widget.onChanged(kelas.first);
    } else {
      widget.onChanged(null);
    }
  }

  @override
  Widget build(BuildContext context) {
    // daftar mapel unik, urut nama
    final mapel = <String, String>{for (final k in widget.pilihan) k.mapelId: k.mapel};
    final urutMapel = mapel.entries.toList()..sort((a, b) => a.value.compareTo(b.value));
    final kelas = _kelasUntuk(_mapelId);
    final kunciKelas = kelas.any((k) => k.kunci == widget.kunci) ? widget.kunci : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          initialValue: mapel.containsKey(_mapelId) ? _mapelId : null,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Mata pelajaran'),
          items: [
            for (final m in urutMapel)
              DropdownMenuItem(value: m.key, child: Text(m.value, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: _gantiMapel,
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          // key: daftar kelas berganti saat mapel diganti
          key: ValueKey('kelas-$_mapelId-$kunciKelas'),
          initialValue: kunciKelas,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: 'Kelas',
            hintText: _mapelId == null ? 'Pilih mata pelajaran dulu' : null,
          ),
          items: [
            for (final k in kelas) DropdownMenuItem(value: k.kunci, child: Text('Kelas ${k.namaKelas}')),
          ],
          onChanged: _mapelId == null
              ? null
              : (v) => widget.onChanged(kelas.where((k) => k.kunci == v).firstOrNull),
        ),
      ],
    );
  }
}
