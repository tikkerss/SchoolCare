import 'models.dart';

class KontakOrangTua {
  const KontakOrangTua({required this.nama, required this.hubungan, required this.noWhatsapp});

  final String nama;
  final String hubungan; // Ayah / Ibu / Wali
  final String noWhatsapp; // dari profiles.no_whatsapp

  /// Sapaan untuk pesan WhatsApp.
  String get sapaan => switch (hubungan) {
    'Ayah' => 'Bapak',
    'Ibu' => 'Ibu',
    _ => 'Bapak/Ibu',
  };
}

class KontakSiswa {
  const KontakSiswa({required this.siswa, required this.orangTua});
  final Siswa siswa;
  final List<KontakOrangTua> orangTua;
}

abstract class KontakRepository {
  Future<Kelas?> getKelasWali();
  Future<List<KontakSiswa>> getKontakOrangTua(String kelasId);
}
