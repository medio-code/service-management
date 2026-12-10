import 'odometer_tracker.dart';

/// Satu pengisian BBM yang diperlukan untuk statistik harga/biaya.
class FuelPoint {
  final DateTime date;
  final int pricePerLiter;
  final double liters;
  final int totalCost;
  final String? type;
  const FuelPoint({
    required this.date,
    required this.pricePerLiter,
    required this.liters,
    required this.totalCost,
    this.type,
  });
}

class FuelPriceStats {
  final int last;
  final int? previous;
  final double average; // rata-rata tertimbang liter
  final int min;
  final int max;
  final List<FuelPoint> series; // urut tanggal naik

  const FuelPriceStats({
    required this.last,
    required this.previous,
    required this.average,
    required this.min,
    required this.max,
    required this.series,
  });

  /// Selisih harga terakhir terhadap sebelumnya (null bila belum ada).
  int? get change => previous == null ? null : last - previous!;
}

class FuelPeriodCost {
  final int cost;
  final double liters;
  final int fills;

  /// Rupiah per km pada periode yang sama; null bila jarak belum diketahui.
  final int? costPerKm;
  const FuelPeriodCost(this.cost, this.liters, this.fills, this.costPerKm);
}

class FuelInsights {
  /// Daftar jenis BBM baku untuk form.
  static const types = [
    'Pertalite',
    'Pertamax',
    'Pertamax Turbo',
    'Solar',
    'Dexlite',
  ];

  static String? normalizeType(String? t) {
    final s = t?.trim();
    return s == null || s.isEmpty ? null : s;
  }

  /// Statistik harga per liter. [type] null = semua jenis.
  static FuelPriceStats? priceStats(List<FuelPoint> all, {String? type}) {
    final pts =
        all
            .where(
              (p) =>
                  type == null ||
                  normalizeType(p.type)?.toLowerCase() == type.toLowerCase(),
            )
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    if (pts.isEmpty) return null;
    final liters = pts.fold<double>(0, (s, p) => s + p.liters);
    final weighted = liters > 0
        ? pts.fold<double>(0, (s, p) => s + p.pricePerLiter * p.liters) / liters
        : pts.fold<double>(0, (s, p) => s + p.pricePerLiter) / pts.length;
    final prices = pts.map((p) => p.pricePerLiter);
    return FuelPriceStats(
      last: pts.last.pricePerLiter,
      previous: pts.length > 1 ? pts[pts.length - 2].pricePerLiter : null,
      average: weighted,
      min: prices.reduce((a, b) => a < b ? a : b),
      max: prices.reduce((a, b) => a > b ? a : b),
      series: pts,
    );
  }

  /// Harga terakhir untuk jenis tertentu (untuk isi otomatis form).
  static int? lastPriceFor(List<FuelPoint> all, String type) =>
      priceStats(all, type: type)?.last;

  /// Biaya BBM dalam periode bergulir, plus Rp/km dari jarak tempuh.
  static FuelPeriodCost periodCost(
    List<FuelPoint> fuels,
    List<OdoReading> readings,
    TrackPeriod period,
    DateTime now,
  ) {
    final start = OdometerTracker.periodStart(period, now);
    final inRange = fuels.where((f) => f.date.isAfter(start)).toList();
    final cost = inRange.fold(0, (s, f) => s + f.totalCost);
    final liters = inRange.fold<double>(0, (s, f) => s + f.liters);
    final dist = OdometerTracker.distance(readings, period, now);
    final perKm = dist.hasData && dist.km > 0 && cost > 0
        ? (cost / dist.km).round()
        : null;
    return FuelPeriodCost(cost, liters, inRange.length, perKm);
  }
}
