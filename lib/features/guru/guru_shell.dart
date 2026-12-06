import 'package:material_ui/material_ui.dart';
import 'package:schoolcare/features/auth/pages/profil_page.dart';
import 'package:schoolcare/features/guru/pages/jadwal_page.dart';
import 'package:schoolcare/features/guru/pages/rekap_nilai_page.dart';
import 'package:schoolcare/features/guru/pages/tugas_page.dart';
import 'package:schoolcare/shared/widgets/app_bottom_nav.dart';

/// Kerangka tampilan Guru (route '/guru'): navigasi bawah 4 tab.
///   Jadwal → absensi mengajar, berita acara, absensi siswa per jam
///   Info Kelas → tugas, ulangan (harian / UTS / UAS), dan pengumuman kelas; penilaian
///   Nilai  → rekap nilai per kelas & mapel + input nilai final untuk rapor
///   Profil → guru wali kelas membuka "Menu Wali Kelas" dari sini
class GuruShell extends StatefulWidget {
  const GuruShell({super.key});

  @override
  State<GuruShell> createState() => _GuruShellState();
}

class _GuruShellState extends State<GuruShell> {
  int _index = 0;

  static const _tabs = <Widget>[
    JadwalPage(),
    TugasPage(),
    RekapNilaiPage(),
    // Profil + tombol Keluar; guru wali kelas juga melihat tombol "Menu Wali Kelas" di sini.
    ProfilPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _tabs),
      bottomNavigationBar: AppBottomNav(
        index: _index,
        onTap: (i) => setState(() => _index = i),
        items: const [
          AppBottomNavItem(ikon: Icons.calendar_today_outlined, label: 'Jadwal'),
          AppBottomNavItem(ikon: Icons.assignment_outlined, label: 'Info Kelas'),
          AppBottomNavItem(ikon: Icons.grading_outlined, label: 'Nilai'),
          AppBottomNavItem(ikon: Icons.person_outline, label: 'Profil'),
        ],
      ),
    );
  }
}
