// ignore_for_file: recursive_getters
import 'package:drift/drift.dart';
import '../../constants/app_constants.dart';

@DataClassName('Vehicle')
class Vehicles extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  TextColumn get type => text().check(type.isIn(VehicleType.all))();
  TextColumn get plateNumber => text().nullable()();
  TextColumn get brandModel => text().nullable()();
  IntColumn get year => integer().nullable()();
  IntColumn get currentOdometer => integer()
      .withDefault(const Constant(0))
      .check(currentOdometer.isBiggerOrEqualValue(0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}
