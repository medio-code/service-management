import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/services/notification_service.dart';

class VehicleRepository {
  final AppDatabase _db;
  final NotificationService _notifications;

  VehicleRepository(this._db, this._notifications);

  Stream<List<Vehicle>> watchAll() => (_db.select(_db.vehicles)
        ..orderBy([(t) => OrderingTerm.asc(t.name)]))
      .watch();

  Stream<Vehicle?> watchActive() => (_db.select(_db.vehicles)
        ..where((t) => t.isActive.equals(true))
        ..orderBy([(t) => OrderingTerm.asc(t.id)])
        ..limit(1))
      .watchSingleOrNull();

  /// Aman walau (karena bug/impor) ada lebih dari satu baris aktif.
  Future<Vehicle?> getActive() => (_db.select(_db.vehicles)
        ..where((t) => t.isActive.equals(true))
        ..orderBy([(t) => OrderingTerm.asc(t.id)])
        ..limit(1))
      .getSingleOrNull();

  /// Kendaraan pertama otomatis menjadi kendaraan aktif.
  Future<int> add(VehiclesCompanion entry) {
    return _db.transaction(() async {
      final hasActive = await getActive() != null;
      return _db
          .into(_db.vehicles)
          .insert(entry.copyWith(isActive: Value(!hasActive)));
    });
  }

  Future<void> update(int id, VehiclesCompanion entry) =>
      (_db.update(_db.vehicles)..where((t) => t.id.equals(id))).write(entry);

  Future<void> setActive(int vehicleId) {
    return _db.transaction(() async {
      await _db
          .update(_db.vehicles)
          .write(const VehiclesCompanion(isActive: Value(false)));
      await (_db.update(_db.vehicles)..where((t) => t.id.equals(vehicleId)))
          .write(const VehiclesCompanion(isActive: Value(true)));
    });
  }

  /// Satu UPDATE atomik: hanya menaikkan odometer, tidak pernah menurunkan.
  Future<bool> raiseOdometerIfHigher(int vehicleId, int odometer) async {
    final rows = await (_db.update(_db.vehicles)
          ..where((t) =>
              t.id.equals(vehicleId) &
              t.currentOdometer.isSmallerThanValue(odometer)))
        .write(VehiclesCompanion(currentOdometer: Value(odometer)));
    return rows > 0;
  }

  /// Catat pembacaan odometer manual. Odometer kendaraan hanya boleh naik;
  /// angka lebih kecil dari odometer saat ini ditolak.
  Future<void> recordOdometer(int vehicleId, int odometer,
      {DateTime? date}) async {
    final v = await (_db.select(_db.vehicles)
          ..where((t) => t.id.equals(vehicleId)))
        .getSingle();
    if (odometer < v.currentOdometer) {
      throw ArgumentError(
          'Odometer tidak boleh lebih kecil dari ${v.currentOdometer} km.');
    }
    await _db.transaction(() async {
      await _db.into(_db.odometerLogs).insert(OdometerLogsCompanion.insert(
            vehicleId: vehicleId,
            readingDate: date ?? DateTime.now(),
            odometer: odometer,
          ));
      await raiseOdometerIfHigher(vehicleId, odometer);
    });
  }

  Stream<List<OdometerLog>> watchOdometerLogs(int vehicleId) =>
      (_db.select(_db.odometerLogs)
            ..where((t) => t.vehicleId.equals(vehicleId)))
          .watch();

  /// Menetapkan odometer ke MAX(odometer) dari log servis dan BBM.
  /// Dipakai setelah log dihapus atau salah input.
  Future<int> recalculateOdometer(int vehicleId) async {
    final s = _db.serviceLogs.odometer.max();
    final f = _db.fuelLogs.odometer.max();
    final sMax = await (_db.selectOnly(_db.serviceLogs)
          ..addColumns([s])
          ..where(_db.serviceLogs.vehicleId.equals(vehicleId)))
        .map((r) => r.read(s))
        .getSingle();
    final fMax = await (_db.selectOnly(_db.fuelLogs)
          ..addColumns([f])
          ..where(_db.fuelLogs.vehicleId.equals(vehicleId)))
        .map((r) => r.read(f))
        .getSingle();
    final o = _db.odometerLogs.odometer.max();
    final oMax = await (_db.selectOnly(_db.odometerLogs)
          ..addColumns([o])
          ..where(_db.odometerLogs.vehicleId.equals(vehicleId)))
        .map((r) => r.read(o))
        .getSingle();
    final value =
        [sMax ?? 0, fMax ?? 0, oMax ?? 0].reduce((a, b) => a > b ? a : b);
    await update(vehicleId, VehiclesCompanion(currentOdometer: Value(value)));
    return value;
  }

  Future<void> delete(int vehicleId) async {
    final reminderIds = (await (_db.select(_db.reminders)
              ..where((t) => t.vehicleId.equals(vehicleId)))
            .get())
        .map((r) => r.id)
        .toList();

    await _db.transaction(() async {
      await (_db.delete(_db.vehicles)..where((t) => t.id.equals(vehicleId)))
          .go();

      if (await getActive() == null) {
        final next = await (_db.select(_db.vehicles)
              ..orderBy([(t) => OrderingTerm.asc(t.id)])
              ..limit(1))
            .getSingleOrNull();
        if (next != null) await setActive(next.id);
      }
    });

    for (final id in reminderIds) {
      await _notifications.cancelReminder(id);
    }
  }
}
