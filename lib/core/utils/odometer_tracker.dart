import '../../features/reminders/data/reminder_repository.dart';

/// Satu pembacaan odometer pada suatu tanggal.
class OdoReading {
  final DateTime date;
  final int odometer;
  const OdoReading(this.date, this.odometer);
}

class PeriodDistance {
  /// Jarak tempuh dalam periode (km).
  final int km;

  /// true bila data tertua lebih baru dari awal periode (jarak = sejak data
  /// pertama), false bila periode terisi penuh.
  final bool partial;

  /// false bila belum ada cukup data (kurang dari 2 pembacaan).
  final bool hasData;
  const PeriodDistance(this.km, {this.partial = false, this.hasData = true});
}

enum TrackPeriod { week, month, year }

class OdometerTracker {
  static DateTime periodStart(TrackPeriod p, DateTime now) => switch (p) {
    TrackPeriod.week => DateTime(now.year, now.month, now.day - 7),
    TrackPeriod.month => ReminderRepository.addMonths(
      DateTime(now.year, now.month, now.day),
      -1,
    ),
    TrackPeriod.year => ReminderRepository.addMonths(
      DateTime(now.year, now.month, now.day),
      -12,
    ),
  };

  /// Jarak = odometer terbaru − odometer pada awal periode (pembacaan terakhir
  /// pada/ sebelum awal periode; bila tidak ada, pembacaan tertua).
  static PeriodDistance distance(
    List<OdoReading> readings,
    TrackPeriod period,
    DateTime now,
  ) {
    if (readings.length < 2) return const PeriodDistance(0, hasData: false);
    final sorted = [...readings]
      ..sort((a, b) {
        final c = a.date.compareTo(b.date);
        return c != 0 ? c : a.odometer.compareTo(b.odometer);
      });
    final start = periodStart(period, now);
    final latest = sorted
        .map((r) => r.odometer)
        .reduce((a, b) => a > b ? a : b);

    OdoReading? base;
    for (final r in sorted) {
      if (!r.date.isAfter(start)) base = r;
    }
    final partial = base == null;
    base ??= sorted.first;
    final km = latest - base.odometer;
    return PeriodDistance(km < 0 ? 0 : km, partial: partial);
  }
}
