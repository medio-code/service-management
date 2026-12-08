import 'package:drift/native.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:material_ui/material_ui.dart';
import 'package:service_management/app.dart';
import 'package:service_management/core/constants/app_constants.dart';
import 'package:service_management/core/database/app_database.dart';
import 'package:service_management/core/providers.dart';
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
    final container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      notificationServiceProvider.overrideWithValue(_Quiet()),
    ]);
    addTearDown(container.dispose);

    // Seed data lewat repository
    await tester.runAsync(() async {
      final v = await container.read(vehicleRepositoryProvider).add(
          VehiclesCompanion.insert(
              name: 'Avanza', type: VehicleType.car));
      await container.read(fuelRepositoryProvider).add(
          vehicleId: v,
          refuelDate: DateTime.now().subtract(const Duration(days: 10)),
          odometer: 1000,
          liters: 30,
          pricePerLiter: 10000);
      await container.read(fuelRepositoryProvider).add(
          vehicleId: v,
          refuelDate: DateTime.now(),
          odometer: 1300,
          liters: 20,
          pricePerLiter: 10000);
      await container.read(reminderRepositoryProvider).create(
          vehicleId: v,
          title: 'Ganti oli',
          triggerType: TriggerType.odometer,
          recurring: true,
          intervalKm: 5000);
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });

    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const MyApp()));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    expect(tester.takeException(), isNull, reason: 'dashboard');
    expect(find.text('AVANZA'), findsOneWidget);
    expect(find.text('Pengingat terdekat'), findsOneWidget);
    expect(find.textContaining('15,00 km/L'), findsOneWidget);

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

  testWidgets('halaman sambutan tampil dan "Mulai" membuka aplikasi',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      notificationServiceProvider.overrideWithValue(_Quiet()),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const MyApp(showWelcome: true)));
    await tester.pumpAndSettle();
    expect(find.text('JejakKM'), findsOneWidget);
    expect(find.text('Mulai'), findsOneWidget);
    await tester.tap(find.text('Mulai'));
    await tester.pumpAndSettle();
    expect(find.text('JejakKM'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
