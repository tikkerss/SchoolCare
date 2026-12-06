enum StatusAbsen {
  hadir('H', 'Hadir'),
  terlambat('T', 'Terlambat'),
  izin('I', 'Izin'),
  sakit('S', 'Sakit'),
  alpa('A', 'Alpa');

  const StatusAbsen(this.kode, this.label);
  final String kode;
  final String label;

  String get dbValue => name;

  static StatusAbsen fromDb(String value) => StatusAbsen.values.firstWhere((s) => s.name == value);
}

class Kelas {
  const Kelas({required this.id, required this.namaKelas});
  final String id;
  final String namaKelas;
}

class Siswa {
  const Siswa({required this.id, required this.nis, required this.nama});
  final String id;
  final String nis;
  final String nama;
}

class BarisAbsensi {
  BarisAbsensi({
    required this.siswa,
    this.status = StatusAbsen.hadir,
    this.dariPengajuanIzin = false,
    this.keterangan,
  });

  final Siswa siswa;
  StatusAbsen status;

  final bool dariPengajuanIzin;
  final String? keterangan;
}

class AbsensiHarian {
  const AbsensiHarian({required this.tanggal, required this.status, this.keterangan});
  final DateTime tanggal;
  final StatusAbsen status;
  final String? keterangan;
}

class RiwayatPerubahan {
  const RiwayatPerubahan({
    required this.tanggal,
    required this.statusLama,
    required this.statusBaru,
    required this.diubahOleh,
    required this.waktu,
  });

  final DateTime tanggal;
  final StatusAbsen? statusLama;
  final StatusAbsen statusBaru;
  final String diubahOleh;
  final DateTime waktu;
}

class RekapSiswa {
  const RekapSiswa({required this.siswa, required this.jumlah});

  final Siswa siswa;
  final Map<StatusAbsen, int> jumlah;

  int jml(StatusAbsen s) => jumlah[s] ?? 0;
  int get totalHari => jumlah.values.fold(0, (a, b) => a + b);

  double get persenHadir =>
      totalHari == 0 ? 0 : (jml(StatusAbsen.hadir) + jml(StatusAbsen.terlambat)) / totalHari * 100;
}

class CatatanGuru {
  const CatatanGuru({
    required this.tanggal,
    required this.isi,
    required this.guru,
    required this.waktu,
    this.mapel,
    this.jamKe,
  });

  final DateTime tanggal;
  final String isi;
  final String guru;
  final DateTime waktu;
  final String? mapel;
  final int? jamKe;
}
