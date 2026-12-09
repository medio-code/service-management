import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/splash/presentation/splash_screen.dart';
import 'features/dashboard/presentation/screens/dashboard_screen.dart';
import 'features/garage/presentation/garage_screen.dart';
import 'features/maintenance/presentation/history_screen.dart';
import 'features/settings/presentation/settings_screen.dart';
import 'shared/widgets/floating_nav_bar.dart';
import 'shared/widgets/quick_add_sheet.dart';

class MyApp extends StatelessWidget {
  /// Tampilkan layar pembuka. [firstLaunch]: dengan tombol geser "Mulai";
  /// selain itu masuk otomatis beberapa detik kemudian.
  final bool showSplash;
  final bool firstLaunch;
  const MyApp({super.key, this.showSplash = false, this.firstLaunch = false});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'JejakKM',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      themeMode: ThemeMode.dark,
      home: showSplash
          ? SplashScreen(showStart: firstLaunch)
          : const AppShell(),
    );
  }
}

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: const [
          DashboardScreen(),
          GarageScreen(),
          HistoryScreen(),
          SettingsScreen(),
        ],
      ),
      bottomNavigationBar: FloatingNavBar(
        index: _index,
        onSelect: (i) => setState(() => _index = i),
        onCenterTap: () => showQuickAddSheet(context, ref),
      ),
    );
  }
}
