import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../constants/app_constants.dart';
import 'tables/fuel_logs_table.dart';
import 'tables/odometer_logs_table.dart';
import 'tables/reminders_table.dart';
import 'tables/service_logs_table.dart';
import 'tables/vehicles_table.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [Vehicles, ServiceLogs, FuelLogs, Reminders, OdometerLogs])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  AppDatabase.forTesting(super.e);

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      beforeOpen: (details) async {
        // Wajib: tanpa ini ON DELETE CASCADE / SET NULL tidak berjalan.
        await customStatement('PRAGMA foreign_keys = ON');
      },
      onCreate: (m) async => m.createAll(),
      onUpgrade: (m, from, to) async {
        if (from < 2) {
          await m.addColumn(reminders, reminders.intervalMonths);
        }
        if (from < 3) {
          await m.createTable(odometerLogs);
        }
      },
    );
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'vehicle_manager.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
