import 'package:material_ui/material_ui.dart';
import 'package:schoolcare/core/theme/app_colors.dart';
import 'package:schoolcare/features/orang_tua/data/ortu_models.dart';
import 'package:schoolcare/features/orang_tua/data/ortu_repository.dart';
import 'package:schoolcare/features/orang_tua/widgets/ortu_ui.dart';
import 'package:schoolcare/shared/widgets/ticket_card.dart';

/// Tab Akademik: ringkasan + Tugas · Ujian · Info (pengumuman guru mapel) · Nilai · Rapor.
class AkademikTab extends StatefulWidget {
  const AkademikTab({super.key, required this.anak});

  final Anak anak;

  @override
  State<AkademikTab> createState() => _AkademikTabState();
}

class _AkademikTabState extends State<AkademikTab> {
  final _repo = OrtuRepository();

  // Data awal dipakai bersama oleh kotak statistik dan sub-tab (tidak dimuat dua kali).
  late final String? _kelasId = widget.anak.kelasId;
  late final Future<List<Tugas>>? _tugas = _kelasId == null ? null : _repo.getTugas(widget.anak.kelasId!);
  late final Future<List<Ujian>>? _ujian = _kelasId == null ? null : _repo.getUjian(widget.anak.kelasId!);
  late final Future<List<Nilai>> _nilai = _repo.getNilai(widget.anak.siswaId);
  late final Future<List<String>> _mapelKelas =
      _kelasId == null ? Future.value(<String>[]) : _repo.getMapelKelas(_kelasId!);
  late final Future<(List<Nilai>, List<Tugas>, List<Ujian>)> _ringkasan = (_nilai, _tugas!, _ujian!).wait;

  @override
  Widget build(BuildContext context) {
    final kelasId = _kelasId;
    if (kelasId == null) {
      return const KosongView(pesan: 'Anak belum terdaftar di kelas mana pun.');
    }
    final anak = widget.anak;

    return DefaultTabController(
      length: 5,
      child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 12), child: _statistik()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.softPink, width: 1.5),
            ),
            // TabBar di dalam kartu putih: aktif = kotak pink, teks putih (tema default
            // disiapkan untuk TabBar di AppBar pink).
            child: TabBar(
              labelColor: AppColors.white,
              unselectedLabelColor: AppColors.ink,
              indicatorSize: TabBarIndicatorSize.tab,
              overlayColor: WidgetStatePropertyAll(AppColors.pink.withValues(alpha: 0.08)),
              indicator: BoxDecoration(color: AppColors.pink, borderRadius: BorderRadius.circular(10)),
              labelPadding: const EdgeInsets.symmetric(horizontal: 4),
              labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              tabs: const [
                Tab(text: 'Tugas', height: 36),
                Tab(text: 'Ujian', height: 36),
                Tab(text: 'Info', height: 36),
                Tab(text: 'Nilai', height: 36),
                Tab(text: 'Rapor', height: 36),
              ],
            ),
          ),
        ),
        Expanded(
          child: TabBarView(children: [
            _SubTab<Tugas>(
              awal: _tugas,
              muat: () => _repo.getTugas(kelasId),
              pesanKosong: 'Belum ada tugas.',
              mapelDari: (t) => t.mapel,
              daftarMapel: _mapelKelas,
              builder: _daftarTugas,
            ),
            _SubTab<Ujian>(
              awal: _ujian,
              muat: () => _repo.getUjian(kelasId),
              pesanKosong: 'Belum ada jadwal ujian.',
              mapelDari: (u) => u.mapel,
              daftarMapel: _mapelKelas,
              builder: _daftarUjian,
            ),
            _SubTab<PengumumanKelas>(
              muat: () => _repo.getPengumumanKelas(kelasId),
              pesanKosong: 'Belum ada pengumuman dari guru.',
              mapelDari: (p) => p.mapel,
              daftarMapel: _mapelKelas,
              builder: _daftarPengumuman,
            ),
            _SubTab<Nilai>(
              awal: _nilai,
              muat: () => _repo.getNilai(anak.siswaId),
              pesanKosong: 'Belum ada nilai.',
              builder: _daftarNilai,
            ),
            _SubTab<Rapor>(
              muat: () => _repo.getRapor(anak.siswaId),
              pesanKosong: 'Rapor belum tersedia.\n\nRapor digital bisa dibuka setelah rapor diambil '
                  'di sekolah dan dikonfirmasi oleh wali kelas.',
              builder: _daftarRapor,
            ),
          ]),
        ),
      ]),
    );
  }

  // ------------------------------------------------------------ statistik
  Widget _statistik() => FutureBuilder<(List<Nilai>, List<Tugas>, List<Ujian>)>(
        future: _ringkasan,
        builder: (context, snap) {
          String rata = '–', tugas = '–', ujian = '–';
          final d = snap.data;
          if (d != null) {
            final (n, t, u) = d;
            if (n.isNotEmpty) rata = (n.map((x) => x.nilai).reduce((a, b) => a + b) / n.length).toStringAsFixed(1);
            tugas = '${t.where((x) => !x.lewat).length}';
            final hariIni = DateUtils.dateOnly(DateTime.now());
            ujian = '${u.where((x) => !x.tanggal.isBefore(hariIni)).length}';
          }
          // Di kartu putih supaya kotak pink tetap terlihat di atas latar pink.
          return SoftCard(
            padding: const EdgeInsets.all(10),
            child: Row(children: [
              // Urutan FINAL: orange · softPink · orange.
              Expanded(child: _KotakStat(nilai: rata, label: 'Rata-rata', warna: AppColors.orange)),
              const SizedBox(width: 8),
              Expanded(child: _KotakStat(nilai: tugas, label: 'Tugas aktif', warna: AppColors.softPink)),
              const SizedBox(width: 8),
              Expanded(child: _KotakStat(nilai: ujian, label: 'Ujian dekat', warna: AppColors.orange)),
            ]),
          );
        },
      );

  // ------------------------------------------------------------------ Tugas
  static Widget _daftarTugas(BuildContext context, List<Tugas> list) => ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          final t = list[i];
          return SoftCard(
            onTap: () => _detailTugas(context, t),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                _BadgeMapel(t.mapel),
                const Spacer(),
                if (t.lewat)
                  const Text(
                    'Lewat tenggat',
                    style: TextStyle(color: AppColors.pink, fontSize: 11, fontWeight: FontWeight.w700),
                  ),
              ]),
              const SizedBox(height: 8),
              Text(t.judul, style: _judul),
              const SizedBox(height: 2),
              Text('Tenggat ${OrtuFmt.waktu(t.tenggat)}', style: _ket),
            ]),
          );
        },
      );

  static void _detailTugas(BuildContext context, Tugas t) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (_) => ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          children: [
            Align(alignment: Alignment.centerLeft, child: _BadgeMapel(t.mapel)),
            const SizedBox(height: 8),
            Text(t.judul, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('Tenggat: ${OrtuFmt.waktu(t.tenggat)}', style: _ket),
            if (t.deskripsi != null) ...[
              const SizedBox(height: 12),
              Text(t.deskripsi!, style: const TextStyle(fontSize: 13)),
            ],
            if (t.lampiranUrl != null) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                icon: const Icon(Icons.attach_file),
                label: const Text('Buka lampiran'),
                onPressed: () => OrtuLink.buka(t.lampiranUrl!),
              ),
            ],
          ],
        ),
      );

  // ------------------------------------------------------------ Pengumuman
  static Widget _daftarPengumuman(BuildContext context, List<PengumumanKelas> list) => ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          final p = list[i];
          return SoftCard(
            onTap: () => _detailPengumuman(context, p),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                _BadgeMapel(p.mapel),
                const Spacer(),
                Text(OrtuFmt.tanggal(p.dibuat), style: _ket),
              ]),
              const SizedBox(height: 8),
              Text(p.judul, style: _judul),
              const SizedBox(height: 2),
              Text(p.isi, style: _ket, maxLines: 2, overflow: TextOverflow.ellipsis),
              if (p.diperlukanPada != null) ...[
                const SizedBox(height: 6),
                Text(
                  'Diperlukan ${OrtuFmt.hari(p.diperlukanPada!)}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: p.lewat ? AppColors.inkMuted : AppColors.pink,
                  ),
                ),
              ],
            ]),
          );
        },
      );

  static void _detailPengumuman(BuildContext context, PengumumanKelas p) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (_) => ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          children: [
            Align(alignment: Alignment.centerLeft, child: _BadgeMapel(p.mapel)),
            const SizedBox(height: 8),
            Text(p.judul, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
              [if (p.guru != null) p.guru!, 'Dibagikan ${OrtuFmt.tanggal(p.dibuat)}'].join(' · '),
              style: _ket,
            ),
            if (p.diperlukanPada != null) ...[
              const SizedBox(height: 4),
              Text(
                'Diperlukan pada: ${OrtuFmt.hari(p.diperlukanPada!)}',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.pink),
              ),
            ],
            const SizedBox(height: 12),
            Text(p.isi, style: const TextStyle(fontSize: 14, height: 1.4)),
          ],
        ),
      );

  // ------------------------------------------------------------------ Ujian
  static Widget _daftarUjian(BuildContext context, List<Ujian> list) => ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          final u = list[i];
          return SoftCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _BadgeMapel(u.mapel),
              const SizedBox(height: 8),
              Text(u.judul, style: _judul),
              const SizedBox(height: 2),
              Text(
                [
                  [OrtuFmt.hari(u.tanggal), if (u.jamMulai != null) OrtuFmt.jam(u.jamMulai!)].join(', '),
                  if (u.ruang != null) u.ruang!,
                ].join(' · '),
                style: _ket,
              ),
              if (u.materi != null) ...[
                const SizedBox(height: 6),
                Text('Materi: ${u.materi}', style: const TextStyle(fontSize: 12)),
              ],
            ]),
          );
        },
      );

  // ------------------------------------------------------------------ Nilai
  static Widget _daftarNilai(BuildContext context, List<Nilai> list) {
    final perMapel = <String, List<Nilai>>{};
    for (final n in list) {
      perMapel.putIfAbsent(n.mapel, () => []).add(n);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      children: [
        for (final e in perMapel.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _KartuLipat(
              judul: _BadgeMapel(e.key),
              keterangan:
                  'Rata-rata ${(e.value.map((n) => n.nilai).reduce((a, b) => a + b) / e.value.length).toStringAsFixed(1)}',
              children: [
                for (final n in e.value)
                  ListTile(
                    dense: true,
                    title: Text(n.judul, style: const TextStyle(fontSize: 13)),
                    subtitle: Text(n.jenis.replaceAll('_', ' '), style: _ket),
                    trailing: Text(
                      n.nilai.toStringAsFixed(0),
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: AppColors.pink),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  // ------------------------------------------------------------------ Rapor
  static Widget _daftarRapor(BuildContext context, List<Rapor> list) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        children: [
          for (final r in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _KartuLipat(
                judul: Text('Semester ${r.semester[0].toUpperCase()}${r.semester.substring(1)}', style: _judul),
                keterangan: 'Tahun ajaran ${r.tahunAjaran}',
                children: [
                  for (final n in r.nilai)
                    ListTile(
                      dense: true,
                      title: Text(n.mapel, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                      subtitle: n.deskripsi == null ? null : Text(n.deskripsi!, style: _ket),
                      trailing: Text(
                        '${n.nilaiAkhir?.toStringAsFixed(0) ?? '-'} ${n.predikat ?? ''}',
                        style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.pink),
                      ),
                    ),
                  if (r.catatan != null)
                    ListTile(
                      title: const Text('Catatan wali kelas', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                      subtitle: Text(r.catatan!, style: _ket),
                    ),
                  if (r.fileUrl != null)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: FilledButton.icon(
                        icon: const Icon(Icons.picture_as_pdf),
                        label: const Text('Buka rapor (PDF)'),
                        onPressed: () => OrtuLink.buka(r.fileUrl!),
                      ),
                    ),
                ],
              ),
            ),
        ],
      );

  static const _judul = TextStyle(fontSize: 14, fontWeight: FontWeight.w700);
  static const _ket = TextStyle(fontSize: 12, color: AppColors.inkMuted);
}

class _KotakStat extends StatelessWidget {
  const _KotakStat({required this.nilai, required this.label, required this.warna});

  final String nilai, label;
  final Color warna;

  @override
  Widget build(BuildContext context) {
    final teks = AppColors.teksDi(warna);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(color: warna, borderRadius: BorderRadius.circular(16)),
      // Rata tengah: label di atas, angka besar di bawah.
      child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: teks),
        ),
        Text(
          nilai,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: teks),
        ),
      ]),
    );
  }
}

/// Badge nama mapel (softPink, radius 8).
class _BadgeMapel extends StatelessWidget {
  const _BadgeMapel(this.mapel);
  final String mapel;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: AppColors.softPink, borderRadius: BorderRadius.circular(8)),
        child: Text(mapel, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.black)),
      );
}

/// Kartu yang bisa dibuka-tutup (pengganti Card + ExpansionTile).
class _KartuLipat extends StatelessWidget {
  const _KartuLipat({required this.judul, required this.keterangan, required this.children});

  final Widget judul;
  final String keterangan;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: AppColors.cardShadow,
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          type: MaterialType.transparency,
          child: ExpansionTile(
            shape: const Border(),
            collapsedShape: const Border(),
            iconColor: AppColors.pink,
            collapsedIconColor: AppColors.ink,
            title: Align(alignment: Alignment.centerLeft, child: judul),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(keterangan, style: const TextStyle(fontSize: 12, color: AppColors.inkMuted)),
            ),
            children: children,
          ),
        ),
      );
}

/// Satu sub-tab berisi daftar data. Data tetap tersimpan saat pindah sub-tab,
/// dan bisa ditarik ke bawah untuk memuat ulang.
class _SubTab<T> extends StatefulWidget {
  const _SubTab({required this.muat, required this.builder, required this.pesanKosong, this.awal, this.mapelDari, this.daftarMapel});

  /// Data awal yang sudah dimuat induk (opsional). Muat ulang selalu memanggil [muat].
  final Future<List<T>>? awal;
  final Future<List<T>> Function() muat;
  final Widget Function(BuildContext context, List<T> data) builder;
  final String pesanKosong;

  /// Kalau diisi, muncul dropdown filter mapel ("Semua mapel" = bawaan).
  final String Function(T item)? mapelDari;

  /// Semua mapel di kelas, supaya pilihan dropdown lengkap walau datanya masih kosong.
  final Future<List<String>>? daftarMapel;

  @override
  State<_SubTab<T>> createState() => _SubTabState<T>();
}

class _SubTabState<T> extends State<_SubTab<T>> with AutomaticKeepAliveClientMixin {
  late Future<List<T>> _future = widget.awal ?? widget.muat();

  @override
  bool get wantKeepAlive => true;

  /// Mapel yang dipilih di filter; null = semua mapel.
  String? _mapel;
  List<String> _mapelKelas = const [];

  @override
  void initState() {
    super.initState();
    widget.daftarMapel?.then((m) {
      if (mounted) {
        setState(() {
          _mapelKelas = m;
        });
      }
    });
  }

  // Kurung kurawal penting: setState tidak boleh mengembalikan Future.
  void _muatUlang() {
    setState(() {
      _future = widget.muat();
    });
  }

  Widget _isi(BuildContext context, List<T> data) {
    final ambil = widget.mapelDari;
    if (ambil == null) return widget.builder(context, data);

    final semuaMapel = {..._mapelKelas, ...data.map(ambil)}.toList()..sort();
    final dipilih = semuaMapel.contains(_mapel) ? _mapel : null;
    final tampil = dipilih == null ? data : data.where((x) => ambil(x) == dipilih).toList();

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.softPink, width: 1.5),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String?>(
              value: dipilih,
              isExpanded: true,
              icon: const Icon(Icons.filter_list, color: AppColors.pink),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.ink),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('Semua mata pelajaran')),
                for (final m in semuaMapel) DropdownMenuItem<String?>(value: m, child: Text(m)),
              ],
              onChanged: (v) => setState(() {
                _mapel = v;
              }),
            ),
          ),
        ),
      ),
      Expanded(
        child: tampil.isEmpty
            // Tetap bisa ditarik untuk memuat ulang.
            ? ListView(children: [
                Padding(
                  padding: const EdgeInsets.only(top: 48),
                  child: KosongView(
                    pesan: dipilih == null ? widget.pesanKosong : 'Belum ada data untuk mata pelajaran $dipilih.',
                  ),
                ),
              ])
            : widget.builder(context, tampil),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RefreshIndicator(
      onRefresh: () async {
        _muatUlang();
        await _future;
      },
      child: TungguData<List<T>>(
        future: _future,
        onCobaLagi: _muatUlang,
        // Kalau ada filter mapel, data kosong ditangani _isi supaya dropdown tetap tampil.
        kosong: widget.mapelDari == null ? (d) => d.isEmpty : null,
        pesanKosong: widget.pesanKosong,
        builder: _isi,
      ),
    );
  }
}
