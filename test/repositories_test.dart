import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:service_management/core/constants/app_constants.dart';
import 'package:service_management/core/database/app_database.dart';
import 'package:service_management/core/services/notification_service.dart';
import 'package:service_management/features/fuel/data/fuel_repository.dart';
import 'package:service_management/features/garage/data/vehicle_repository.dart';
import 'package:service_management/features/maintenance/data/service_repository.dart';
import 'package:service_management/core/utils/fuel_insights.dart';
import 'package:service_management/core/utils/odometer_tracker.dart';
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

  test('update odometer manual: naik tercatat, turun ditolak', () async {
    final v = await addVehicle('A');
    await vehicles.recordOdometer(v, 1000, date: DateTime(2026, 1, 1));
    await vehicles.recordOdometer(v, 1500, date: DateTime(2026, 1, 8));
    expect((await vehicles.getActive())!.currentOdometer, 1500);
    expect(() => vehicles.recordOdometer(v, 1400), throwsArgumentError);
    expect((await db.select(db.odometerLogs).get()).length, 2);
  });

  test('jarak tempuh per periode dari pembacaan odometer', () {
    final now = DateTime(2026, 6, 15);
    final r = [
      OdoReading(DateTime(2025, 6, 1), 10000),
      OdoReading(DateTime(2026, 5, 10), 14000),
      OdoReading(DateTime(2026, 6, 1), 14500),
      OdoReading(DateTime(2026, 6, 14), 14800),
    ];
    expect(OdometerTracker.distance(r, TrackPeriod.week, now).km, 300);
    expect(OdometerTracker.distance(r, TrackPeriod.month, now).km, 800);
    final y = OdometerTracker.distance(r, TrackPeriod.year, now);
    expect(y.km, 4800);
    expect(y.partial, isFalse);
    final few = OdometerTracker.distance([r.first], TrackPeriod.week, now);
    expect(few.hasData, isFalse);
  });

  test('statistik harga per liter: terakhir, rata-rata, filter jenis', () {
    FuelPoint pt(int d, int price, double l, String? t) => FuelPoint(
        date: DateTime(2026, 1, d),
        pricePerLiter: price,
        liters: l,
        totalCost: (price * l).round(),
        type: t);
    final all = [
      pt(1, 10000, 10, 'Pertalite'),
      pt(5, 12500, 10, 'Pertamax'),
      pt(9, 10500, 20, 'pertalite'),
    ];
    final s = FuelInsights.priceStats(all)!;
    expect(s.last, 10500);
    expect(s.change, -2000);
    final p = FuelInsights.priceStats(all, type: 'Pertalite')!;
    expect(p.series.length, 2);
    expect(p.last, 10500);
    expect(p.change, 500);
    expect(p.average.round(), 10333);
    expect(FuelInsights.lastPriceFor(all, 'Pertamax'), 12500);
    expect(FuelInsights.priceStats(all, type: 'Solar'), isNull);
  });

  test('biaya BBM per periode + Rp/km', () {
    final now = DateTime(2026, 6, 15);
    final fuels = [
      FuelPoint(
          date: DateTime(2026, 6, 10),
          pricePerLiter: 10000,
          liters: 10,
          totalCost: 100000),
      FuelPoint(
          date: DateTime(2026, 3, 1),
          pricePerLiter: 10000,
          liters: 20,
          totalCost: 200000),
    ];
    final readings = [
      OdoReading(DateTime(2026, 6, 1), 1000),
      OdoReading(DateTime(2026, 6, 14), 1500),
    ];
    final w = FuelInsights.periodCost(fuels, readings, TrackPeriod.week, now);
    expect(w.cost, 100000);
    expect(w.fills, 1);
    final y = FuelInsights.periodCost(fuels, readings, TrackPeriod.year, now);
    expect(y.cost, 300000);
    expect(y.liters, 30);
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
