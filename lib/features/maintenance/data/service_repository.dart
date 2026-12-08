import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/receipt_storage.dart';
import '../../garage/data/vehicle_repository.dart';
import '../../reminders/data/reminder_repository.dart';

class ServiceRepository {
  final AppDatabase _db;
  final VehicleRepository _vehicles;
  final ReminderRepository _reminders;

  ServiceRepository(this._db, this._vehicles, this._reminders);

  Stream<List<ServiceLog>> watchByVehicle(int vehicleId) =>
      (_db.select(_db.serviceLogs)
            ..where((t) => t.vehicleId.equals(vehicleId))
            ..orderBy([
              (t) => OrderingTerm.desc(t.serviceDate),
              (t) => OrderingTerm.desc(t.id),
            ]))
          .watch();

  /// 1. Transaksi DB: insert log, naikkan odometer, geser reminder (atomik).
  /// 2. Setelah commit: batalkan/jadwalkan notifikasi, cek reminder odometer.
  Future<int> recordService({
    required int vehicleId,
    required String category,
    required String title,
    required DateTime serviceDate,
    required int odometer,
    required int totalCost,
    String? workshopName,
    String? receiptImagePath,
    String? notes,
    int? linkedReminderId,
  }) async {
    final result = await _db.transaction(() async {
      final id = await _db
          .into(_db.serviceLogs)
          .insert(
            ServiceLogsCompanion.insert(
              vehicleId: vehicleId,
              reminderId: Value(linkedReminderId),
              category: category,
              title: title,
              serviceDate: serviceDate,
              odometer: odometer,
              totalCost: totalCost,
              workshopName: Value(workshopName),
              receiptImagePath: Value(receiptImagePath),
              notes: Value(notes),
            ),
          );

      await _vehicles.raiseOdometerIfHigher(vehicleId, odometer);

      ReminderRollover? rollover;
      if (linkedReminderId != null) {
        rollover = await _reminders.rolloverInTransaction(
          reminderId: linkedReminderId,
          vehicleId: vehicleId,
          completedOdometer: odometer,
          completedDate: serviceDate,
        );
      }
      return (id: id, rollover: rollover);
    });

    await _reminders.applyRollover(result.rollover);
    await _reminders.checkOdometerReminders(vehicleId);
    return result.id;
  }

  /// Mengubah log servis. Tautan pengingat tidak diubah dan pengingat tidak
  /// dihitung ulang. Odometer kendaraan hanya naik. Foto lama dihapus bila
  /// diganti ([newReceipt]) atau dibuang ([removeReceipt]).
  Future<void> update({
    required ServiceLog log,
    required String category,
    required String title,
    required DateTime serviceDate,
    required int odometer,
    required int totalCost,
    String? workshopName,
    String? notes,
    String? newReceipt,
    bool removeReceipt = false,
  }) async {
    final oldReceipt = log.receiptImagePath;
    final receipt = newReceipt ?? (removeReceipt ? null : oldReceipt);

    await _db.transaction(() async {
      await (_db.update(
        _db.serviceLogs,
      )..where((t) => t.id.equals(log.id))).write(
        ServiceLogsCompanion(
          category: Value(category),
          title: Value(title),
          serviceDate: Value(serviceDate),
          odometer: Value(odometer),
          totalCost: Value(totalCost),
          workshopName: Value(workshopName),
          notes: Value(notes),
          receiptImagePath: Value(receipt),
        ),
      );
      await _vehicles.raiseOdometerIfHigher(log.vehicleId, odometer);
    });

    if (oldReceipt != null && oldReceipt != receipt) {
      await ReceiptStorage.delete(oldReceipt);
    }
    await _reminders.checkOdometerReminders(log.vehicleId);
  }

  /// Menghapus log beserta foto struknya. Odometer kendaraan tidak turun
  /// otomatis (gunakan "Hitung ulang odometer").
  Future<void> delete(ServiceLog log) async {
    await (_db.delete(_db.serviceLogs)..where((t) => t.id.equals(log.id))).go();
    final receipt = log.receiptImagePath;
    if (receipt != null) await ReceiptStorage.delete(receipt);
  }
}
