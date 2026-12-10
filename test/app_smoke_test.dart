import 'package:drift/native.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:service_management/app.dart';
import 'package:service_management/core/constants/app_constants.dart';
import 'package:service_management/core/database/app_database.dart';
import 'package:service_management/core/providers.dart';
import 'package:service_management/features/garage/presentation/add_edit_vehicle_screen.dart';
import 'package:service_management/features/reminders/presentation/add_reminder_screen.dart';
import 'package:service_management/features/fuel/presentation/add_fuel_log_screen.dart';
import 'package:service_management/features/maintenance/presentation/add_service_log_screen.dart';
import 'package:service_management/core/theme/app_theme.dart';
import 'package:service_management/core/services/notification_service.dart';

class _Quiet extends NotificationService {
  @override
  Future<void> scheduleDateReminder({
    required int reminderId,
    required String title,
    required String body,
    required DateTime dueDate,
  }) async {}
  @override
  Future<void> showOdometerAlert({
    required int reminderId,
    required String title,
    required String body,
  }) async {}
  @override
  Future<void> cancelReminder(int reminderId) async {}
}

void main() {
  testWidgets('shell, dashboard, tab, dan form dapat dibuka', (tester) async {
    tester.view.physicalSize = const Size(1080, 2200);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        notificationServiceProvider.overrideWithValue(_Quiet()),
      ],
    );
    addTearDown(container.dispose);

    // Seed data lewat repository
    await tester.runAsync(() async {
      final v = await container
          .read(vehicleRepositoryProvider)
          .add(VehiclesCompanion.insert(name: 'Avanza', type: VehicleType.car));
      await container
          .read(fuelRepositoryProvider)
          .add(
            vehicleId: v,
            refuelDate: DateTime.now().subtract(const Duration(days: 10)),
            odometer: 1000,
            liters: 30,
            pricePerLiter: 10000,
          );
      await container
          .read(fuelRepositoryProvider)
          .add(
            vehicleId: v,
            refuelDate: DateTime.now(),
            odometer: 1300,
            liters: 20,
            pricePerLiter: 10000,
          );
      await container
          .read(reminderRepositoryProvider)
          .create(
            vehicleId: v,
            title: 'Ganti oli',
            triggerType: TriggerType.odometer,
            recurring: true,
            intervalKm: 5000,
          );
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const MyApp()),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    expect(tester.takeException(), isNull, reason: 'dashboard');
    expect(find.text('Avanza'), findsWidgets);
    await tester.scrollUntilVisible(find.text('Pengingat terdekat'), 300);
    expect(find.text('Pengingat terdekat'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('15,00'), -300);
    expect(find.text('15,00'), findsOneWidget);

    // Tab Garasi, Riwayat, Pengaturan
    for (final label in ['Garasi', 'Riwayat', 'Pengaturan']) {
      await tester.tap(find.bySemanticsLabel(label));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: label);
    }

    // Sheet cepat + tiap form
    for (final entry in {
      'Catat Servis': 'Catat Servis',
      'Catat BBM': 'Catat BBM',
      'Tambah Pengingat': 'Tambah Pengingat',
    }.entries) {
      await tester.tap(find.bySemanticsLabel('Tambah catatan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(entry.key).last);
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsWidgets);
      expect(tester.takeException(), isNull, reason: entry.key);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }

    // Riwayat BBM: ketuk item -> sheet -> Ubah membuka form terisi
    await tester.tap(find.bySemanticsLabel('Riwayat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('BBM').last);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('20,00 L').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ubah'));
    await tester.pumpAndSettle();
    expect(find.text('Ubah BBM'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'ubah BBM');
  });

  testWidgets('form servis bertahap: validasi, 4 langkah, tersimpan', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        notificationServiceProvider.overrideWithValue(_Quiet()),
      ],
    );
    addTearDown(container.dispose);

    late Vehicle vehicle;
    await tester.runAsync(() async {
      final id = await container
          .read(vehicleRepositoryProvider)
          .add(VehiclesCompanion.insert(name: 'Avanza', type: VehicleType.car));
      vehicle = (await container.read(vehicleRepositoryProvider).getActive())!;
      expect(vehicle.id, id);
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildAppTheme(),
          home: AddServiceLogScreen(vehicle: vehicle),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Langkah 1: judul kosong -> tertahan
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih jenis servis'), findsOneWidget);
    expect(find.textContaining('wajib diisi'), findsOneWidget);

    await tester.tap(find.text('Perbaikan'));
    await tester.enterText(find.byType(TextFormField).first, 'Ganti kampas');
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Kapan servisnya?'), findsOneWidget);

    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Detail servis'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, '250000');
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Periksa kembali'), findsOneWidget);
    expect(find.text('Ganti kampas'), findsOneWidget);
    expect(find.text('Perbaikan'), findsOneWidget);

    // Kembali satu langkah lalu maju lagi
    await tester.tap(find.text('Kembali'));
    await tester.pumpAndSettle();
    expect(find.text('Detail servis'), findsOneWidget);
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();

    await tester.runAsync(() async {
      await tester.tap(find.text('Simpan'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final logs = await tester.runAsync(() => db.select(db.serviceLogs).get());
    expect(logs!.length, 1);
    expect(logs.first.title, 'Ganti kampas');
    expect(logs.first.category, ServiceCategory.repair);
    expect(logs.first.totalCost, 250000);
  });

  Future<(ProviderContainer, AppDatabase, Vehicle)> setupForm(
    WidgetTester tester,
    Widget Function(Vehicle) screen,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        notificationServiceProvider.overrideWithValue(_Quiet()),
      ],
    );
    addTearDown(container.dispose);
    late Vehicle vehicle;
    await tester.runAsync(() async {
      await container
          .read(vehicleRepositoryProvider)
          .add(VehiclesCompanion.insert(name: 'Avanza', type: VehicleType.car));
      vehicle = (await container.read(vehicleRepositoryProvider).getActive())!;
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(theme: buildAppTheme(), home: screen(vehicle)),
      ),
    );
    await tester.pumpAndSettle();
    return (container, db, vehicle);
  }

  testWidgets('form BBM bertahap: validasi dan tersimpan', (tester) async {
    final (_, db, _) = await setupForm(
      tester,
      (v) => AddFuelLogScreen(vehicle: v),
    );

    expect(find.text('Kapan mengisi BBM?'), findsOneWidget);
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Detail pengisian'), findsOneWidget);

    // Liter & harga kosong -> tertahan
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Detail pengisian'), findsOneWidget);
    expect(find.textContaining('wajib diisi'), findsWidgets);

    await tester.enterText(find.byType(TextFormField).at(0), '20');
    await tester.enterText(find.byType(TextFormField).at(1), '10000');
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Periksa kembali'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('Simpan'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final rows = await tester.runAsync(() => db.select(db.fuelLogs).get());
    expect(rows!.length, 1);
    expect(rows.first.liters, 20);
    expect(rows.first.pricePerLiter, 10000);
  });

  testWidgets('form pengingat bertahap: validasi dan tersimpan', (
    tester,
  ) async {
    final (_, db, _) = await setupForm(
      tester,
      (v) => AddReminderScreen(vehicle: v),
    );

    expect(find.text('Jenis pengingat'), findsOneWidget);
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Jenis pengingat'), findsOneWidget); // nama kosong

    await tester.enterText(find.byType(TextFormField).first, 'Ganti oli');
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Dipicu oleh'), findsOneWidget);

    await tester.tap(find.text('Lanjut')); // interval km kosong
    await tester.pumpAndSettle();
    expect(find.text('Dipicu oleh'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, '5000');
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Periksa kembali'), findsOneWidget);
    expect(find.text('Ganti oli'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('Simpan'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final rows = await tester.runAsync(() => db.select(db.reminders).get());
    expect(rows!.length, 1);
    expect(rows.first.title, 'Ganti oli');
    expect(rows.first.intervalKm, 5000);
  });

  testWidgets('splash: tampil, geser tombol membuka aplikasi', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        notificationServiceProvider.overrideWithValue(_Quiet()),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MyApp(showSplash: true, firstLaunch: true),
      ),
    );
    // animasi berulang -> jangan pumpAndSettle
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(tester.takeException(), isNull);
    expect(find.text('JejakKM'), findsOneWidget);
    expect(find.text('Mulai'), findsOneWidget);

    // geser sebagian saja -> kembali, belum mulai
    await tester.drag(
      find.bySemanticsLabel('Geser untuk mulai'),
      const Offset(60, 0),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('JejakKM'), findsOneWidget);

    // geser penuh
    await tester.drag(
      find.bySemanticsLabel('Geser untuk mulai'),
      const Offset(900, 0),
    );
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    expect(find.text('Belum ada kendaraan'), findsWidgets);
  });

  testWidgets('splash pembukaan berikutnya: tanpa tombol, masuk otomatis', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        notificationServiceProvider.overrideWithValue(_Quiet()),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MyApp(showSplash: true),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(find.bySemanticsLabel('Geser untuk mulai'), findsNothing);
    expect(find.textContaining('Menyiapkan JejakKM'), findsOneWidget);
    expect(find.text('JejakKM'), findsOneWidget);

    // lewat batas waktu -> masuk ke aplikasi sendiri
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(tester.takeException(), isNull);
    expect(find.text('Belum ada kendaraan'), findsWidgets);
    expect(find.textContaining('Menyiapkan'), findsNothing);
  });

  testWidgets('dashboard kosong: semua bagian tetap tampil tanpa kendaraan',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 5000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      notificationServiceProvider.overrideWithValue(_Quiet()),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const MyApp()));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(tester.takeException(), isNull);

    for (final t in [
      'Belum ada kendaraan',
      'Tambah Kendaraan',
      'Odometer',
      'Update odometer',
      'Jarak tempuh',
      'Seminggu',
      'Sebulan',
      'Setahun',
      'Biaya BBM',
      'Harga BBM per liter',
      'Efisiensi BBM · km/L',
      'Biaya bulan ini',
      'Pengingat aktif',
      'Servis',
      'BBM',
      'Pengingat',
      'Backup',
      'Pengingat terdekat',
      'Tidak ada pengingat aktif.',
      'Pengeluaran 6 bulan',
      'Belum ada pengeluaran',
      'Riwayat Servis',
      'Riwayat BBM',
    ]) {
      for (var i = 0; i < 30 && !tester.any(find.text(t)); i++) {
        await tester.drag(
            find.byType(Scrollable).first, const Offset(0, -400));
        await tester.pump();
      }
      expect(find.text(t), findsWidgets, reason: t);
    }

    // Aksi cepat tanpa kendaraan -> form tambah kendaraan
    await tester.scrollUntilVisible(find.text('Servis').first, -400,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Servis').first);
    await tester.pumpAndSettle();
    expect(find.byType(AddEditVehicleScreen), findsOneWidget);
  });
}
