class FuelLogEntry {
  final int id;
  final DateTime refuelDate;
  final int odometer;
  final double liters;
  final int totalCost; // rupiah
  final bool isFullTank;

  const FuelLogEntry({
    required this.id,
    required this.refuelDate,
    required this.odometer,
    required this.liters,
    required this.totalCost,
    required this.isFullTank,
  });
}

class FuelConsumptionResult {
  final int logId;
  final DateTime date;
  final int distanceKm;
  final double totalLitersConsumed;
  final double kmPerLiter; // 2 desimal
  final int costPerKm; // rupiah, dibulatkan

  const FuelConsumptionResult({
    required this.logId,
    required this.date,
    required this.distanceKm,
    required this.totalLitersConsumed,
    required this.kmPerLiter,
    required this.costPerKm,
  });
}

/// Metode full-to-full: liter dan biaya diakumulasi sejak pengisian penuh
/// terakhir sampai pengisian penuh berikutnya, termasuk pengisian parsial di
/// antaranya. Pengisian parsial sebelum full pertama diabaikan.
class FuelCalculator {
  static List<FuelConsumptionResult> calculateFullToFull(
    List<FuelLogEntry> logs,
  ) {
    if (logs.length < 2) return [];

    final sorted = List<FuelLogEntry>.from(logs)
      ..sort((a, b) {
        final byOdo = a.odometer.compareTo(b.odometer);
        return byOdo != 0 ? byOdo : a.refuelDate.compareTo(b.refuelDate);
      });

    final results = <FuelConsumptionResult>[];
    int? lastFullOdometer;
    double accLiters = 0;
    int accCost = 0;

    for (final log in sorted) {
      if (lastFullOdometer == null) {
        if (log.isFullTank) lastFullOdometer = log.odometer;
        continue;
      }

      accLiters += log.liters;
      accCost += log.totalCost;

      if (log.isFullTank) {
        final distance = log.odometer - lastFullOdometer;
        if (distance > 0 && accLiters > 0) {
          results.add(FuelConsumptionResult(
            logId: log.id,
            date: log.refuelDate,
            distanceKm: distance,
            totalLitersConsumed: accLiters,
            kmPerLiter: (distance / accLiters * 100).round() / 100,
            costPerKm: (accCost / distance).round(),
          ));
        }
        lastFullOdometer = log.odometer;
        accLiters = 0;
        accCost = 0;
      }
    }
    return results;
  }

  /// Rata-rata terbobot: total km / total liter.
  static double calculateAverageKmPerLiter(
    List<FuelConsumptionResult> results,
  ) {
    if (results.isEmpty) return 0;
    final km = results.fold<int>(0, (s, r) => s + r.distanceKm);
    final liters = results.fold<double>(0, (s, r) => s + r.totalLitersConsumed);
    if (liters == 0) return 0;
    return (km / liters * 100).round() / 100;
  }
}
