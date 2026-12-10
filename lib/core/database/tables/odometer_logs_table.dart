// ignore_for_file: recursive_getters
import 'package:drift/drift.dart';
import 'vehicles_table.dart';

/// Catatan pembacaan odometer manual (tombol "Update odometer").
/// Dipakai untuk menghitung jarak tempuh per periode bersama log servis/BBM.
@DataClassName('OdometerLog')
@TableIndex(
    name: 'idx_odometer_logs_vehicle_date', columns: {#vehicleId, #readingDate})
class OdometerLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get vehicleId => integer().references(
        Vehicles,
        #id,
        onDelete: KeyAction.cascade,
      )();
  DateTimeColumn get readingDate => dateTime()();
  IntColumn get odometer => integer().check(odometer.isBiggerOrEqualValue(0))();
}
