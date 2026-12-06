import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schoolcare/core/theme/app_colors.dart';
import 'package:schoolcare/features/orang_tua/data/ortu_models.dart';
import 'package:schoolcare/features/orang_tua/data/ortu_repository.dart';
import 'package:schoolcare/features/orang_tua/pages/aktivitas_harian_page.dart';
import 'package:schoolcare/features/orang_tua/pages/form_izin_page.dart';
import 'package:schoolcare/features/orang_tua/pages/kontak_guru_page.dart';
import 'package:schoolcare/features/orang_tua/widgets/kehadiran_mapel_ui.dart';
import 'package:schoolcare/features/orang_tua/widgets/ortu_ui.dart';
import 'package:schoolcare/shared/widgets/emotikon_kehadiran.dart';
import 'package:schoolcare/shared/widgets/gemes.dart';
import 'package:schoolcare/shared/widgets/status_badge.dart';
import 'package:schoolcare/shared/widgets/ticket_card.dart';

typedef _DataBeranda = (AbsensiHarian?, List<AktivitasKelas>, List<PengumumanSingkat>, KehadiranMapelHari?);

/// Tab Beranda: kehadiran hari ini, pelajaran yang sedang berlangsung,
/// menu cepat, dan pengumuman terbaru.
class BerandaTab extends StatefulWidget {
  const BerandaTab({
    super.key,
    required this.anak,
    required this.onLihatKehadiran,
    this.onLihatAkademik,
    this.pemilihAnak,
  });

  final Anak anak;
  final VoidCallback onLihatKehadiran;
  final VoidCallback? onLihatAkademik;

  /// Chip kelas / pemilih anak dari halaman induk (ditaruh di samping tanggal).
  final Widget? pemilihAnak;

  @override
  State<BerandaTab> createState() => _BerandaTabState();
}

class _BerandaTabState extends State<BerandaTab> {
  final _repo = OrtuRepository();
  late Future<_DataBeranda> _future = _muat();

  /// Absensi bulan ini, hanya untuk progress bar "Kehadiran (bulan)".
  late Future<List<AbsensiHarian>> _bulanIni = _muatBulan();
  late final VoidCallback _berhentiPantau;

  @override
  void initState() {
    super.initState();
    // Kehadiran di beranda ikut berubah otomatis (mis. setelah mengajukan izin).
    void muatUlang() {
      if (mounted) _muatUlang();
    }

    // Absen pagi berubah, atau guru mapel menyimpan catatan kehadiran anak di jam pelajarannya.
    final berhenti1 = _repo.pantauAbsensi(widget.anak.siswaId, muatUlang);
    final berhenti2 = _repo.pantauAbsensiMapel(widget.anak.siswaId, muatUlang);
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

  /// Empat data diambil BERSAMAAN supaya beranda lebih cepat terbuka.
  /// Catatan guru mapel bersifat tambahan: kalau gagal dimuat, beranda tetap tampil tanpa itu.
  Future<_DataBeranda> _muat() {
    final kelasId = widget.anak.kelasId;
    return (
      _repo.getAbsensiHariIni(widget.anak.siswaId),
      kelasId == null ? Future.value(<AktivitasKelas>[]) : _repo.getAktivitasHarian(kelasId, DateTime.now()),
      _repo.getPengumumanTerbaru(),
      _repo
          .getKehadiranMapel(widget.anak.siswaId, DateTime.now())
          .then<KehadiranMapelHari?>((v) => v, onError: (Object _) => null),
    ).wait;
  }

  Future<List<AbsensiHarian>> _muatBulan() => _repo.getAbsensiBulan(widget.anak.siswaId, DateTime.now());

  void _muatUlang() => setState(() {
    _future = _muat();
    _bulanIni = _muatBulan();
  });

  void _buka(Widget halaman) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => halaman));

  /// "Andi Pratama" → "Andi"
  static String _namaDepan(String nama) => nama.trim().split(' ').first;

  static const _ket = TextStyle(fontSize: 12, color: AppColors.inkMuted);
  static const _ketDiPink = TextStyle(fontSize: 12, color: AppColors.white);
  static const _judulKartu = TextStyle(fontSize: 14, fontWeight: FontWeight.w700);

  // Teks di atas kotak softYellow/softPink: hitam bold.
  static const _labelMuda = TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.black);
  static const _ketMuda = TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.black);

  @override
  Widget build(BuildContext context) {
    final anak = widget.anak;

    return RefreshIndicator(
      onRefresh: () async {
        _muatUlang();
        await _future;
      },
      child: TungguData<_DataBeranda>(
        future: _future,
        onCobaLagi: _muatUlang,
        builder: (context, data) {
          final (absen, aktivitas, pengumuman, mapel) = data;
          final berlangsung = aktivitas.where((a) => a.sedangBerlangsung);
          final sekarang = berlangsung.isEmpty ? null : berlangsung.first;

          // Catatan guru mapel hari ini (info saja; kehadiran resmi tetap absen pagi).
          final catatanSekarang = sekarang == null ? null : mapel?.perJadwal[sekarang.jadwalId];
          final perhatian = mapel == null
              ? const <AktivitasKelas>[]
              : aktivitas.where((a) => mapel.perluPerhatian(a.jadwalId)).toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              // ---- judul (Tasi cukup yang mengintip di kartu kehadiran)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        const TextSpan(text: 'Hari ini, '),
                        // Nama anak disorot softYellow (pink tidak terbaca di atas latar pink).
                        TextSpan(
                          text: _namaDepan(anak.nama),
                          style: const TextStyle(color: AppColors.softYellow),
                        ),
                        const TextSpan(text: ' di sekolah'),
                      ],
                    ),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppColors.white,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(OrtuFmt.hari(DateTime.now()), style: _ketDiPink),
                      if (widget.pemilihAnak != null) widget.pemilihAnak!,
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // ---- Kehadiran hari ini: balon chat + label, pojok tergigit, Tasi ngintip
              BalonChat(
                label: absen == null ? null : 'Wali kelas · ${DateFormat('HH.mm').format(absen.diperbarui)}',
                gigitan: true,
                intip: const MaskotTasi(size: 112),
                onTap: widget.onLihatKehadiran,
                // kanan dilonggarkan untuk kepala Tasi yang mengintip
                padding: const EdgeInsets.fromLTRB(16, 20, 104, 18),
                child: Row(
                  children: [
                    EmotikonKehadiran(absen?.status, size: 64),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Kehadiran hari ini',
                            style: TextStyle(fontSize: 11, color: AppColors.inkMuted),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            absen == null ? 'Belum diabsen' : StatusBadge.labelOf(absen.status),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            absen == null
                                ? 'Wali kelas belum mengisi absensi pagi'
                                : absen.keterangan ?? 'Diperbarui ${OrtuFmt.jamMenit(absen.diperbarui)}',
                            style: _ket,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _ProgressBulan(future: _bulanIni),

              // ---- Perlu diperhatikan: hadir saat absen pagi, tetapi dicatat tidak masuk di jam pelajaran
              if (perhatian.isNotEmpty) ...[
                const SizedBox(height: 12),
                _PeringatanMapel(
                  namaAnak: _namaDepan(anak.nama),
                  jam: perhatian,
                  kehadiran: mapel!,
                  onTap: () => _buka(AktivitasHarianPage(anak: anak)),
                ),
              ],

              // ---- Pelajaran sekarang
              const JudulBagian('Sekarang'),
              if (sekarang == null)
                SoftCard(
                  onTap: () => _buka(AktivitasHarianPage(anak: anak)),
                  child: const Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Tidak ada pelajaran berlangsung', style: _judulKartu),
                            SizedBox(height: 2),
                            Text('Lihat semua aktivitas kelas hari ini', style: _ket),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right, color: AppColors.ink),
                    ],
                  ),
                )
              else
                TicketCard(
                  jamMulai: OrtuFmt.jam(sekarang.jamMulai),
                  jamSelesai: OrtuFmt.jam(sekarang.jamSelesai),
                  labelAtas: 'Jam ${sekarang.jamKe}',
                  sorot: true,
                  onTap: () => _buka(AktivitasHarianPage(anak: anak)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(sekarang.mapel, style: _judulKartu),
                                const SizedBox(height: 2),
                                Text(
                                  sekarang.infoKegiatan ??
                                      [
                                        sekarang.guruMengajar,
                                        if (sekarang.ruang != null) sekarang.ruang!,
                                      ].join(' · '),
                                  style: _ket,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          StatusChip(sekarang.statusKelas),
                        ],
                      ),
                      if (catatanSekarang != null) ...[
                        const SizedBox(height: 10),
                        BarisKehadiranMapel(
                          catatan: catatanSekarang,
                          perhatian: mapel?.perluPerhatian(sekarang.jadwalId) ?? false,
                        ),
                      ],
                    ],
                  ),
                ),

              // ---- Menu
              const JudulBagian('Menu'),
              // Menu glossy langsung di atas latar pink (label putih).
              // Row (bukan GridView rasio tetap) supaya tinggi mengikuti isi dan tidak overflow
              // saat label 2 baris / ukuran teks diperbesar.
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final m in <Widget>[
                    MenuKotak(
                      ikon: Icons.edit_note,
                      label: 'Izin / Sakit',
                      warna: AppColors.orange,
                      onTap: () => _buka(FormIzinPage(anak: anak)),
                    ),
                    MenuKotak(
                      ikon: Icons.timeline,
                      label: 'Aktivitas',
                      warna: AppColors.softYellow,
                      onTap: () => _buka(AktivitasHarianPage(anak: anak)),
                    ),
                    MenuKotak(
                      ikon: Icons.assignment_outlined,
                      label: 'Tugas',
                      warna: AppColors.softPink,
                      onTap: widget.onLihatAkademik ?? () {},
                    ),
                    MenuKotak(
                      ikon: Icons.chat_outlined,
                      label: 'Chat Guru',
                      warna: AppColors.white,
                      onTap: () => _buka(KontakGuruPage(anak: anak)),
                    ),
                  ])
                    Expanded(child: m),
                ],
              ),

              // ---- Pengumuman terbaru
              const JudulBagian('Pengumuman'),
              if (pengumuman.isEmpty) const Text('Belum ada pengumuman.', style: _ketDiPink),
              for (final p in pengumuman)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: KertasTempel(
                    onTap: () => _detailPengumuman(p),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.campaign_outlined, color: AppColors.black),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p.judul, style: _judulKartu.copyWith(color: AppColors.black)),
                              const SizedBox(height: 2),
                              Text(p.isi, maxLines: 2, overflow: TextOverflow.ellipsis, style: _ketMuda),
                              const SizedBox(height: 4),
                              Text(OrtuFmt.tanggal(p.tanggal), style: _labelMuda),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  void _detailPengumuman(PengumumanSingkat p) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      children: [
        Text(p.judul, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(OrtuFmt.waktu(p.tanggal), style: _ket),
        const Divider(height: 32),
        Text(p.isi, style: const TextStyle(fontSize: 13)),
      ],
    ),
  );
}

/// Kartu kuning: anak hadir saat absen pagi, tetapi guru mapel mencatat izin/sakit/alpa di jam tertentu.
/// Hanya informasi; kehadiran resmi tetap absen pagi. Ketuk untuk membuka Aktivitas Harian.
class _PeringatanMapel extends StatelessWidget {
  const _PeringatanMapel({
    required this.namaAnak,
    required this.jam,
    required this.kehadiran,
    required this.onTap,
  });

  final String namaAnak;
  final List<AktivitasKelas> jam;
  final KehadiranMapelHari kehadiran;
  final VoidCallback onTap;

  static const _teks = TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.black);

  /// "• Matematika (Jam 3) — sakit: pusing, ke UKS"
  String _baris(AktivitasKelas a) {
    final c = kehadiran.perJadwal[a.jadwalId]!;
    final status = StatusBadge.labelOf(c.status).toLowerCase();
    final ket = c.keterangan == null ? '' : ': ${c.keterangan}';
    return '• ${a.mapel} (Jam ${a.jamKe}) — $status$ket';
  }

  @override
  Widget build(BuildContext context) => SoftCard(
    warna: AppColors.softYellow,
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
    onTap: onTap,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, color: AppColors.black, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$namaAnak hadir saat absen pagi, tetapi tidak masuk di jam pelajaran:',
                style: _teks.copyWith(fontSize: 13),
              ),
              const SizedBox(height: 4),
              for (final a in jam) Text(_baris(a), style: _teks),
              const SizedBox(height: 4),
              const Text(
                'Info dari guru mapel. Kehadiran resmi tetap absen pagi.',
                style: TextStyle(fontSize: 11, color: AppColors.black),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Progress bar bergaris "Kehadiran (bulan)  hadir/tercatat hari".
/// Hadir = status hadir atau terlambat; tercatat = hari yang sudah diabsen bulan ini.
class _ProgressBulan extends StatelessWidget {
  const _ProgressBulan({required this.future});

  final Future<List<AbsensiHarian>> future;

  @override
  Widget build(BuildContext context) => FutureBuilder<List<AbsensiHarian>>(
    future: future,
    builder: (context, snap) {
      final list = snap.data;
      if (list == null || list.isEmpty) return const SizedBox.shrink();
      final hadir = list.where((a) => a.status == 'hadir' || a.status == 'terlambat').length;
      return SoftCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Kehadiran ${DateFormat('MMMM', 'id_ID').format(DateTime.now())}',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  '$hadir/${list.length} hari',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.pink),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ProgressBergaris(nilai: hadir / list.length),
          ],
        ),
      );
    },
  );
}
