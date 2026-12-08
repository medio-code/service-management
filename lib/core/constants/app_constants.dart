class VehicleType {
  static const car = 'CAR';
  static const motorcycle = 'MOTORCYCLE';
  static const all = [car, motorcycle];

  static String label(String v) => v == car ? 'Mobil' : 'Motor';
}

class ServiceCategory {
  static const routineService = 'ROUTINE_SERVICE';
  static const repair = 'REPAIR';
  static const sparePart = 'SPARE_PART';
  static const taxAdmin = 'TAX_ADMIN';
  static const other = 'OTHER';
  static const all = [routineService, repair, sparePart, taxAdmin, other];

  static String label(String v) => switch (v) {
        routineService => 'Servis Rutin',
        repair => 'Perbaikan',
        sparePart => 'Suku Cadang',
        taxAdmin => 'Pajak & Administrasi',
        _ => 'Lainnya',
      };
}

class TriggerType {
  static const odometer = 'ODOMETER';
  static const date = 'DATE';
  static const both = 'BOTH';
  static const all = [odometer, date, both];

  static String label(String v) => switch (v) {
        odometer => 'Kilometer',
        date => 'Tanggal',
        _ => 'Keduanya',
      };
}

class AppConstants {
  /// Notifikasi odometer dikirim saat sisa KM <= nilai ini.
  static const odometerWarningKm = 300;

  /// Jam (waktu lokal) notifikasi reminder berbasis tanggal.
  static const reminderHour = 8;
}
