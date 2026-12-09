import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/providers.dart';
import 'core/services/notification_service.dart';
import 'features/splash/presentation/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final notifications = NotificationService();
  await notifications.init();

  final container = ProviderContainer(
    overrides: [notificationServiceProvider.overrideWithValue(notifications)],
  );

  // Jadwal bisa hilang (data dibersihkan, perangkat berganti): pulihkan.
  try {
    await container.read(reminderRepositoryProvider).rescheduleAll();
  } catch (_) {}

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: MyApp(showSplash: true, firstLaunch: !await SplashGate.hasSeen()),
    ),
  );
}
