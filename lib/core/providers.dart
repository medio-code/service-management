import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/fuel/data/fuel_repository.dart';
import '../features/garage/data/vehicle_repository.dart';
import '../features/maintenance/data/service_repository.dart';
import '../features/reminders/data/reminder_repository.dart';
import 'database/app_database.dart';
import 'services/backup_service.dart';
import 'services/notification_service.dart';
import 'utils/fuel_calculator.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

// Di-override di main() setelah init() selesai.
final notificationServiceProvider = Provider<NotificationService>(
    (ref) => throw UnimplementedError('override di main()'));

final vehicleRepositoryProvider = Provider((ref) => VehicleRepository(
    ref.watch(databaseProvider), ref.watch(notificationServiceProvider)));

final reminderRepositoryProvider = Provider((ref) => ReminderRepository(
    ref.watch(databaseProvider), ref.watch(notificationServiceProvider)));

final serviceRepositoryProvider = Provider((ref) => ServiceRepository(
    ref.watch(databaseProvider),
    ref.watch(vehicleRepositoryProvider),
    ref.watch(reminderRepositoryProvider)));

final fuelRepositoryProvider = Provider((ref) => FuelRepository(
    ref.watch(databaseProvider),
    ref.watch(vehicleRepositoryProvider),
    ref.watch(reminderRepositoryProvider)));

final backupServiceProvider =
    Provider((ref) => BackupService(ref.watch(databaseProvider)));

// ---- Data stream ----

final vehiclesProvider = StreamProvider<List<Vehicle>>(
    (ref) => ref.watch(vehicleRepositoryProvider).watchAll());

final activeVehicleProvider = StreamProvider<Vehicle?>(
    (ref) => ref.watch(vehicleRepositoryProvider).watchActive());

final serviceLogsProvider =
    StreamProvider.family<List<ServiceLog>, int>((ref, vehicleId) =>
        ref.watch(serviceRepositoryProvider).watchByVehicle(vehicleId));

final fuelLogsProvider = StreamProvider.family<List<FuelLog>, int>(
    (ref, vehicleId) =>
        ref.watch(fuelRepositoryProvider).watchByVehicle(vehicleId));

final odometerLogsProvider = StreamProvider.family<List<OdometerLog>, int>(
    (ref, vehicleId) =>
        ref.watch(vehicleRepositoryProvider).watchOdometerLogs(vehicleId));

final remindersProvider = StreamProvider.family<List<Reminder>, int>(
    (ref, vehicleId) =>
        ref.watch(reminderRepositoryProvider).watchByVehicle(vehicleId));

/// Hasil konsumsi BBM full-to-full per kendaraan.
final fuelResultsProvider =
    Provider.family<List<FuelConsumptionResult>, int>((ref, vehicleId) {
  final logs = ref.watch(fuelLogsProvider(vehicleId)).value ?? const [];
  return FuelCalculator.calculateFullToFull(logs
      .map((l) => FuelLogEntry(
            id: l.id,
            refuelDate: l.refuelDate,
            odometer: l.odometer,
            liters: l.liters,
            totalCost: l.totalCost,
            isFullTank: l.isFullTank,
          ))
      .toList());
});
