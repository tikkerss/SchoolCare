import 'package:material_ui/material_ui.dart';
import 'package:schoolcare/shared/widgets/permukaan.dart';

import '../data/absensi_repository.dart';
import '../data/models.dart';
import '../utils/format_tanggal.dart';
import '../widgets/status_badge.dart';

class DetailSiswaPage extends StatefulWidget {
  const DetailSiswaPage({super.key, required this.repository, required this.rekap, required this.bulan});

  final AbsensiRepository repository;
  final RekapSiswa rekap;
  final DateTime bulan;

  @override
  State<DetailSiswaPage> createState() => _DetailSiswaPageState();
}

class _DetailSiswaPageState extends State<DetailSiswaPage> {
  List<AbsensiHarian> _harian = [];
  List<RiwayatPerubahan> _riwayat = [];
  List<CatatanGuru> _catatan = [];
  String? _errorCatatan; // catatan gagal dimuat tidak menggagalkan tab lain
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final id = widget.rekap.siswa.id;
      // Dua query jalan bersamaan.
      final hasil = await Future.wait([
        widget.repository.getAbsensiSiswa(id, widget.bulan),
        widget.repository.getRiwayatPerubahan(id, widget.bulan),
      ]);
      // Catatan dimuat terpisah: kalau tabel catatan_siswa belum ada / gagal,
      // tab Harian dan Riwayat tetap tampil.
      List<CatatanGuru> catatan = [];
      String? errorCatatan;
      try {
        catatan = await widget.repository.getCatatanGuru(id, widget.bulan);
      } catch (e) {
        errorCatatan = 'Catatan guru belum bisa dimuat.\n$e';
      }
      setState(() {
        _harian = hasil[0] as List<AbsensiHarian>;
        _riwayat = hasil[1] as List<RiwayatPerubahan>;
        _catatan = catatan;
        _errorCatatan = errorCatatan;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Gagal memuat data: $e';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.rekap;
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(r.siswa.nama),
          bottom: TabBar(
            tabs: [
              const Tab(text: 'Harian'),
              const Tab(text: 'Riwayat'),
              Tab(text: _catatan.isEmpty ? 'Catatan Guru' : 'Catatan (${_catatan.length})'),
            ],
          ),
        ),
        body: LembarPutih(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'NIS ${r.siswa.nis}  •  ${formatBulan(widget.bulan)}  •  '
                      'Hadir ${r.persenHadir.toStringAsFixed(0)}%',
                      style: TextStyle(color: warnaPersen(r.persenHadir)),
                    ),
                    const SizedBox(height: 8),
                    RingkasanStatus(jumlah: r.jumlah),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _error != null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!),
                            const SizedBox(height: 12),
                            OutlinedButton(onPressed: _muat, child: const Text('Coba lagi')),
                          ],
                        ),
                      )
                    : TabBarView(children: [_tabHarian(), _tabRiwayat(), _tabCatatan()]),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabHarian() {
    if (_harian.isEmpty) {
      return const Center(child: Text('Belum ada data absensi.'));
    }
    return ListView.separated(
      itemCount: _harian.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (ctx, i) {
        final a = _harian[i];
        final jmlCatatan = _catatan.where((c) => _hariSama(c.tanggal, a.tanggal)).length;
        final baris = [
          if (a.keterangan != null) a.keterangan!,
          if (jmlCatatan > 0) '📝 $jmlCatatan catatan guru',
        ];
        return ListTile(
          title: Text(formatTanggal(a.tanggal)),
          subtitle: baris.isEmpty ? null : Text(baris.join('\n')),
          trailing: StatusBadge(a.status),
          // Ketuk tanggal yang punya catatan untuk langsung membaca catatannya.
          onTap: jmlCatatan == 0 ? null : () => DefaultTabController.of(ctx).animateTo(2),
        );
      },
    );
  }

  Widget _tabRiwayat() {
    if (_riwayat.isEmpty) {
      return const Center(child: Text('Belum ada perubahan status di bulan ini.'));
    }
    return ListView.separated(
      itemCount: _riwayat.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final p = _riwayat[i];
        return ListTile(
          leading: const Icon(Icons.history),
          // Wrap (bukan Row) supaya badge tidak overflow di layar sempit.
          title: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 4,
            children: [
              if (p.statusLama != null) ...[
                StatusBadge(p.statusLama!),
                const Icon(Icons.arrow_forward, size: 16),
              ],
              StatusBadge(p.statusBaru),
            ],
          ),
          subtitle: Text(
            'Absensi ${formatTanggalPendek(p.tanggal)}\n'
            'oleh ${p.diubahOleh} • ${formatTanggalPendek(p.waktu)}, ${formatJam(p.waktu)}',
          ),
          isThreeLine: true,
        );
      },
    );
  }

  bool _hariSama(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  Widget _tabCatatan() {
    if (_errorCatatan != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_errorCatatan!, textAlign: TextAlign.center),
        ),
      );
    }
    if (_catatan.isEmpty) {
      return const Center(child: Text('Belum ada catatan dari guru mapel di bulan ini.'));
    }
    return ListView.separated(
      itemCount: _catatan.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final c = _catatan[i];
        final mapel = [if (c.mapel != null) c.mapel!, if (c.jamKe != null) 'jam ke-${c.jamKe}'].join(' • ');
        return ListTile(
          leading: const Icon(Icons.sticky_note_2_outlined),
          title: Text(c.isi),
          subtitle: Text(
            '${formatTanggalPendek(c.tanggal)}${mapel.isEmpty ? '' : ' • $mapel'}\n'
            'oleh ${c.guru} • ${formatJam(c.waktu)}',
          ),
          isThreeLine: true,
        );
      },
    );
  }
}
