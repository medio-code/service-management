import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:service_management/core/constants/app_constants.dart';
import 'package:service_management/core/database/app_database.dart';
import 'package:service_management/core/services/notification_service.dart';
import 'package:service_management/features/fuel/data/fuel_repository.dart';
import 'package:service_management/features/garage/data/vehicle_repository.dart';
import 'package:service_management/features/maintenance/data/service_repository.dart';
import 'package:service_management/features/reminders/data/reminder_repository.dart';

class FakeNotifications extends NotificationService {
  final List<String> log = [];
  @override
  Future<void> scheduleDateReminder({
    required int reminderId,
    required String title,
    required String body,
    required DateTime dueDate,
  }) async => log.add('schedule:$reminderId');
  @override
  Future<void> showOdometerAlert({
    required int reminderId,
    required String title,
    required String body,
  }) async => log.add('alert:$reminderId');
  @override
  Future<void> cancelReminder(int reminderId) async =>
      log.add('cancel:$reminderId');
}

void main() {
  late AppDatabase db;
  late FakeNotifications notif;
  late VehicleRepository vehicles;
  late ReminderRepository reminders;
  late ServiceRepository services;
  late FuelRepository fuel;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    notif = FakeNotifications();
    vehicles = VehicleRepository(db, notif);
    reminders = ReminderRepository(db, notif);
    services = ServiceRepository(db, vehicles, reminders);
    fuel = FuelRepository(db, vehicles, reminders);
  });
  tearDown(() => db.close());

  Future<int> addVehicle(String name) =>
      vehicles.add(VehiclesCompanion.insert(name: name, type: VehicleType.car));

  test(
    'kendaraan pertama otomatis aktif; hapus aktif memindahkan aktif',
    () async {
      final a = await addVehicle('A');
      final b = await addVehicle('B');
      expect((await vehicles.getActive())!.id, a);
      await vehicles.delete(a);
      expect((await vehicles.getActive())!.id, b);
    },
  );

  test('addMonths menjepit akhir bulan & lintas tahun', () {
    expect(ReminderRepository.addMonths(DateTime(2026, 1, 31), 1),
        DateTime(2026, 2, 28));
    expect(ReminderRepository.addMonths(DateTime(2026, 11, 15), 3),
        DateTime(2027, 2, 15));
    expect(ReminderRepository.addMonths(DateTime(2024, 2, 29), 12),
        DateTime(2025, 2, 28));
  });

  test('odometer hanya naik', () async {
    final v = await addVehicle('A');
    await vehicles.raiseOdometerIfHigher(v, 500);
    await vehicles.raiseOdometerIfHigher(v, 300);
    expect((await vehicles.getActive())!.currentOdometer, 500);
  });

  test('reminder berulang bergeser setelah servis ditautkan', () async {
    final v = await addVehicle('A');
    final r = await reminders.create(
      vehicleId: v,
      title: 'Ganti oli',
      triggerType: TriggerType.both,
      recurring: true,
      intervalKm: 5000,
      intervalMonths: 6,
      lastDoneOdometer: 1000,
      lastDoneDate: DateTime(2026, 1, 1),
    );
    await services.recordService(
      vehicleId: v,
      category: ServiceCategory.routineService,
      title: 'Oli',
      serviceDate: DateTime(2026, 7, 1),
      odometer: 6200,
      totalCost: 300000,
      linkedReminderId: r,
    );
    final row = await (db.select(
      db.reminders,
    )..where((t) => t.id.equals(r))).getSingle();
    expect(row.isCompleted, isFalse);
    expect(row.nextDueOdometer, 11200);
    expect(row.nextDueDate, DateTime(2027, 1, 1));
  });

  test(
    'reminder sekali pakai: selesai setelah servis, tidak berulang',
    () async {
      final v = await addVehicle('A');
      final r = await reminders.create(
        vehicleId: v,
        title: 'Perpanjang STNK',
        triggerType: TriggerType.date,
        recurring: false,
        targetDate: DateTime(2099, 3, 12),
      );
      expect(notif.log, contains('schedule:$r'));
      await services.recordService(
        vehicleId: v,
        category: ServiceCategory.taxAdmin,
        title: 'STNK',
        serviceDate: DateTime(2026, 3, 1),
        odometer: 100,
        totalCost: 1000000,
        linkedReminderId: r,
      );
      final row = await (db.select(
        db.reminders,
      )..where((t) => t.id.equals(r))).getSingle();
      expect(row.isCompleted, isTrue);
      expect(notif.log.last, 'cancel:$r');
    },
  );

  test('sekali pakai tanpa target ditolak', () async {
    final v = await addVehicle('A');
    expect(
      () => reminders.create(
        vehicleId: v,
        title: 'x',
        triggerType: TriggerType.odometer,
        recurring: false,
      ),
      throwsArgumentError,
    );
  });

  test('peringatan odometer dikirim sekali saja', () async {
    final v = await addVehicle('A');
    final r = await reminders.create(
      vehicleId: v,
      title: 'Ban',
      triggerType: TriggerType.odometer,
      recurring: false,
      targetOdometer: 1000,
    );
    await fuel.add(
      vehicleId: v,
      refuelDate: DateTime(2026, 1, 1),
      odometer: 800,
      liters: 5,
      pricePerLiter: 10000,
    );
    await fuel.add(
      vehicleId: v,
      refuelDate: DateTime(2026, 1, 2),
      odometer: 850,
      liters: 5,
      pricePerLiter: 10000,
    );
    expect(notif.log.where((e) => e == 'alert:$r'), hasLength(1));
  });

  test('BBM: odometer mundur ditolak', () async {
    final v = await addVehicle('A');
    await fuel.add(
      vehicleId: v,
      refuelDate: DateTime(2026, 1, 2),
      odometer: 900,
      liters: 5,
      pricePerLiter: 10000,
    );
    expect(
      () => fuel.add(
        vehicleId: v,
        refuelDate: DateTime(2026, 1, 3),
        odometer: 800,
        liters: 5,
        pricePerLiter: 10000,
      ),
      throwsA(isA<OdometerInconsistentException>()),
    );
  });

  test('hapus kendaraan membatalkan notifikasi reminder', () async {
    final v = await addVehicle('A');
    final r = await reminders.create(
      vehicleId: v,
      title: 'x',
      triggerType: TriggerType.date,
      recurring: false,
      targetDate: DateTime(2099, 1, 1),
    );
    await vehicles.delete(v);
    expect(notif.log, contains('cancel:$r'));
  });

  test(
    'ubah BBM: boleh mengubah dirinya sendiri, tolak urutan salah',
    () async {
      final v = await addVehicle('A');
      final a = await fuel.add(
        vehicleId: v,
        refuelDate: DateTime(2026, 1, 1),
        odometer: 1000,
        liters: 5,
        pricePerLiter: 10000,
      );
      final b = await fuel.add(
        vehicleId: v,
        refuelDate: DateTime(2026, 1, 5),
        odometer: 1100,
        liters: 5,
        pricePerLiter: 10000,
      );

      // Menaikkan odometer b sendiri (tanpa terhalang nilai lamanya) boleh.
      await fuel.update(
        id: b,
        vehicleId: v,
        refuelDate: DateTime(2026, 1, 5),
        odometer: 1200,
        liters: 6,
        pricePerLiter: 11000,
        isFullTank: true,
      );
      final row = await (db.select(
        db.fuelLogs,
      )..where((t) => t.id.equals(b))).getSingle();
      expect(row.odometer, 1200);
      expect(row.totalCost, 66000);
      expect((await vehicles.getActive())!.currentOdometer, 1200);

      // Odometer a melebihi b (tanggal a lebih awal) ditolak.
      expect(
        () => fuel.update(
          id: a,
          vehicleId: v,
          refuelDate: DateTime(2026, 1, 1),
          odometer: 1500,
          liters: 5,
          pricePerLiter: 10000,
          isFullTank: true,
        ),
        throwsA(isA<OdometerInconsistentException>()),
      );
    },
  );

  test('ubah servis: field berubah dan odometer kendaraan naik', () async {
    final v = await addVehicle('A');
    final id = await services.recordService(
      vehicleId: v,
      category: ServiceCategory.repair,
      title: 'Rem',
      serviceDate: DateTime(2026, 2, 1),
      odometer: 500,
      totalCost: 100000,
    );
    final log = await (db.select(
      db.serviceLogs,
    )..where((t) => t.id.equals(id))).getSingle();
    await services.update(
      log: log,
      category: ServiceCategory.sparePart,
      title: 'Kampas rem',
      serviceDate: DateTime(2026, 2, 2),
      odometer: 800,
      totalCost: 250000,
      workshopName: 'Bengkel A',
    );
    final row = await (db.select(
      db.serviceLogs,
    )..where((t) => t.id.equals(id))).getSingle();
    expect(row.title, 'Kampas rem');
    expect(row.totalCost, 250000);
    expect(row.workshopName, 'Bengkel A');
    expect((await vehicles.getActive())!.currentOdometer, 800);
  });
}
