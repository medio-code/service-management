import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../features/fuel/data/fuel_repository.dart';
import '../features/garage/data/vehicle_repository.dart';
import '../features/maintenance/data/service_repository.dart';
import '../features/reminders/data/reminder_repository.dart';
import 'database/app_database.dart';
import 'services/backup_service.dart';
import 'services/drive_sync_service.dart';
import 'services/google_account_service.dart';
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

final googleAccountServiceProvider =
    Provider((ref) => GoogleAccountService());

final driveSyncServiceProvider = Provider((ref) => DriveSyncService(
    ref.watch(googleAccountServiceProvider),
    ref.watch(backupServiceProvider)));

/// Akun Google yang sedang login (null = belum login). Login bersifat opsional.
class GoogleAccountNotifier extends Notifier<GoogleSignInAccount?> {
  @override
  GoogleSignInAccount? build() {
    _restore();
    return null;
  }

  Future<void> _restore() async {
    try {
      state = await ref.read(googleAccountServiceProvider).restore();
    } catch (_) {
      // Login tidak wajib; abaikan kegagalan pemulihan sesi.
    }
  }

  Future<void> signIn() async {
    state = await ref.read(googleAccountServiceProvider).signIn();
  }

  Future<void> signOut() async {
    await ref.read(googleAccountServiceProvider).signOut();
    state = null;
  }
}

final googleAccountProvider =
    NotifierProvider<GoogleAccountNotifier, GoogleSignInAccount?>(
        GoogleAccountNotifier.new);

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
