// ignore_for_file: recursive_getters
import 'package:drift/drift.dart';
import '../../constants/app_constants.dart';
import 'reminders_table.dart';
import 'vehicles_table.dart';

@DataClassName('ServiceLog')
@TableIndex(
    name: 'idx_service_logs_vehicle_date', columns: {#vehicleId, #serviceDate})
class ServiceLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get vehicleId => integer().references(
        Vehicles,
        #id,
        onDelete: KeyAction.cascade,
      )();
  IntColumn get reminderId => integer().nullable().references(
        Reminders,
        #id,
        onDelete: KeyAction.setNull,
      )();
  TextColumn get category => text().check(category.isIn(ServiceCategory.all))();
  TextColumn get title => text().withLength(min: 1, max: 150)();
  DateTimeColumn get serviceDate => dateTime()();
  IntColumn get odometer => integer().check(odometer.isBiggerOrEqualValue(0))();
  IntColumn get totalCost =>
      integer().check(totalCost.isBiggerOrEqualValue(0))(); // rupiah
  TextColumn get workshopName => text().nullable()();
  TextColumn get receiptImagePath => text().nullable()(); // nama file saja
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}
