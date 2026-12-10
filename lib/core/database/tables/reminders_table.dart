// ignore_for_file: recursive_getters
import 'package:drift/drift.dart';
import '../../constants/app_constants.dart';
import 'vehicles_table.dart';

@DataClassName('Reminder')
@TableIndex(
    name: 'idx_reminders_vehicle_completed',
    columns: {#vehicleId, #isCompleted})
class Reminders extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get vehicleId => integer().references(
        Vehicles,
        #id,
        onDelete: KeyAction.cascade,
      )();
  TextColumn get title => text().withLength(min: 1, max: 150)();
  TextColumn get triggerType =>
      text().check(triggerType.isIn(TriggerType.all))();

  /// Interval null di kedua kolom = reminder sekali pakai (target langsung
  /// di next_due_*).
  IntColumn get intervalKm => integer().nullable()();
  IntColumn get intervalDays => integer().nullable()();

  /// Periode kalender (bulan; 1 tahun = 12 bulan). Menggantikan intervalDays
  /// untuk reminder baru; intervalDays tetap dibaca untuk data lama.
  IntColumn get intervalMonths => integer().nullable()();
  IntColumn get lastDoneOdometer => integer().nullable()();
  DateTimeColumn get lastDoneDate => dateTime().nullable()();
  IntColumn get nextDueOdometer => integer().nullable()();
  DateTimeColumn get nextDueDate => dateTime().nullable()();
  BoolColumn get odometerAlertSent =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
}
