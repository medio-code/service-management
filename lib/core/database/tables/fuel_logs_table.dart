// ignore_for_file: recursive_getters
import 'package:drift/drift.dart';
import 'vehicles_table.dart';

@DataClassName('FuelLog')
@TableIndex(
    name: 'idx_fuel_logs_vehicle_date', columns: {#vehicleId, #refuelDate})
class FuelLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get vehicleId => integer().references(
        Vehicles,
        #id,
        onDelete: KeyAction.cascade,
      )();
  DateTimeColumn get refuelDate => dateTime()();
  IntColumn get odometer => integer().check(odometer.isBiggerOrEqualValue(0))();
  RealColumn get liters => real().check(liters.isBiggerThanValue(0))();
  IntColumn get pricePerLiter =>
      integer().check(pricePerLiter.isBiggerThanValue(0))(); // rupiah
  IntColumn get totalCost =>
      integer().check(totalCost.isBiggerOrEqualValue(0))(); // rupiah
  TextColumn get fuelType => text().nullable()();
  BoolColumn get isFullTank => boolean().withDefault(const Constant(true))();
  TextColumn get notes => text().nullable()();
}
