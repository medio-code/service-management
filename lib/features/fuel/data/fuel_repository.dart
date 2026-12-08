import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../garage/data/vehicle_repository.dart';
import '../../reminders/data/reminder_repository.dart';

class OdometerInconsistentException implements Exception {
  final String message;
  const OdometerInconsistentException(this.message);
  @override
  String toString() => message;
}

class FuelRepository {
  final AppDatabase _db;
  final VehicleRepository _vehicles;
  final ReminderRepository _reminders;

  FuelRepository(this._db, this._vehicles, this._reminders);

  Stream<List<FuelLog>> watchByVehicle(int vehicleId) =>
      (_db.select(_db.fuelLogs)
            ..where((t) => t.vehicleId.equals(vehicleId))
            ..orderBy([
              (t) => OrderingTerm.desc(t.refuelDate),
              (t) => OrderingTerm.desc(t.id),
            ]))
          .watch();

  Future<int> add({
    required int vehicleId,
    required DateTime refuelDate,
    required int odometer,
    required double liters,
    required int pricePerLiter,
    int? totalCost,
    String? fuelType,
    bool isFullTank = true,
    String? notes,
  }) async {
    if (odometer < 0 || liters <= 0 || pricePerLiter <= 0) {
      throw ArgumentError('Odometer, liter, dan harga per liter harus valid.');
    }

    final id = await _db.transaction(() async {
      await _assertOdometerConsistent(vehicleId, refuelDate, odometer);

      final id = await _db
          .into(_db.fuelLogs)
          .insert(
            FuelLogsCompanion.insert(
              vehicleId: vehicleId,
              refuelDate: refuelDate,
              odometer: odometer,
              liters: liters,
              pricePerLiter: pricePerLiter,
              totalCost: totalCost ?? (liters * pricePerLiter).round(),
              fuelType: Value(fuelType),
              isFullTank: Value(isFullTank),
              notes: Value(notes),
            ),
          );
      await _vehicles.raiseOdometerIfHigher(vehicleId, odometer);
      return id;
    });

    await _reminders.checkOdometerReminders(vehicleId);
    return id;
  }

  /// Mengubah catatan BBM. Validasi urutan odometer dijalankan ulang
  /// (mengabaikan catatan itu sendiri). Odometer kendaraan hanya naik.
  Future<void> update({
    required int id,
    required int vehicleId,
    required DateTime refuelDate,
    required int odometer,
    required double liters,
    required int pricePerLiter,
    int? totalCost,
    String? fuelType,
    required bool isFullTank,
    String? notes,
  }) async {
    if (odometer < 0 || liters <= 0 || pricePerLiter <= 0) {
      throw ArgumentError('Odometer, liter, dan harga per liter harus valid.');
    }
    await _db.transaction(() async {
      await _assertOdometerConsistent(
        vehicleId,
        refuelDate,
        odometer,
        excludeId: id,
      );
      await (_db.update(_db.fuelLogs)..where((t) => t.id.equals(id))).write(
        FuelLogsCompanion(
          refuelDate: Value(refuelDate),
          odometer: Value(odometer),
          liters: Value(liters),
          pricePerLiter: Value(pricePerLiter),
          totalCost: Value(totalCost ?? (liters * pricePerLiter).round()),
          fuelType: Value(fuelType),
          isFullTank: Value(isFullTank),
          notes: Value(notes),
        ),
      );
      await _vehicles.raiseOdometerIfHigher(vehicleId, odometer);
    });
    await _reminders.checkOdometerReminders(vehicleId);
  }

  Future<void> delete(int id) =>
      (_db.delete(_db.fuelLogs)..where((t) => t.id.equals(id))).go();

  /// Odometer harus searah dengan tanggal.
  Future<void> _assertOdometerConsistent(
    int vehicleId,
    DateTime date,
    int odometer, {
    int? excludeId,
  }) async {
    final prev =
        await (_db.select(_db.fuelLogs)
              ..where(
                (t) =>
                    t.vehicleId.equals(vehicleId) &
                    (excludeId == null
                        ? const Constant(true)
                        : t.id.equals(excludeId).not()) &
                    t.refuelDate.isSmallerOrEqualValue(date),
              )
              ..orderBy([
                (t) => OrderingTerm.desc(t.refuelDate),
                (t) => OrderingTerm.desc(t.id),
              ])
              ..limit(1))
            .getSingleOrNull();
    if (prev != null && odometer < prev.odometer) {
      throw OdometerInconsistentException(
        'Odometer ($odometer) lebih kecil dari pengisian sebelumnya (${prev.odometer}).',
      );
    }

    final next =
        await (_db.select(_db.fuelLogs)
              ..where(
                (t) =>
                    t.vehicleId.equals(vehicleId) &
                    (excludeId == null
                        ? const Constant(true)
                        : t.id.equals(excludeId).not()) &
                    t.refuelDate.isBiggerThanValue(date),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.refuelDate)])
              ..limit(1))
            .getSingleOrNull();
    if (next != null && odometer > next.odometer) {
      throw OdometerInconsistentException(
        'Odometer ($odometer) lebih besar dari pengisian sesudahnya (${next.odometer}).',
      );
    }
  }
}
