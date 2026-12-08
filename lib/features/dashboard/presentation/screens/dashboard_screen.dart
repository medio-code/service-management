import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/fuel_calculator.dart';
import '../../../../shared/widgets/common.dart';
import '../../../garage/presentation/add_edit_vehicle_screen.dart';
import '../../../maintenance/presentation/history_screen.dart';
import '../../../reminders/presentation/reminder_list_screen.dart';
import '../../../settings/presentation/settings_screen.dart';
import '../widgets/expense_chart_widget.dart';
import '../widgets/odometer_card.dart';
import '../widgets/upcoming_reminder_card.dart';

String _greeting() {
  final h = DateTime.now().hour;
  if (h < 11) return 'Selamat pagi';
  if (h < 15) return 'Selamat siang';
  if (h < 18) return 'Selamat sore';
  return 'Selamat malam';
}

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activeVehicleProvider);
    return active.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (v) => v == null
          ? SafeArea(
              child: EmptyState(
                icon: Icons.directions_car_outlined,
                title: 'Selamat datang!',
                message: 'Tambahkan kendaraan pertamamu untuk mulai mencatat.',
                actionLabel: 'Tambah Kendaraan',
                onAction: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const AddEditVehicleScreen())),
              ),
            )
          : _Body(vehicle: v),
    );
  }
}

class _Body extends ConsumerWidget {
  final Vehicle vehicle;
  const _Body({required this.vehicle});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminders =
        ref.watch(remindersProvider(vehicle.id)).value ?? const <Reminder>[];
    final services =
        ref.watch(serviceLogsProvider(vehicle.id)).value ?? const <ServiceLog>[];
    final fuels =
        ref.watch(fuelLogsProvider(vehicle.id)).value ?? const <FuelLog>[];
    final avg = FuelCalculator.calculateAverageKmPerLiter(
        ref.watch(fuelResultsProvider(vehicle.id)));

    final expenses = computeMonthlyExpenses(services, fuels);
    final thisMonth = expenses.last.total;
    final alertCount = reminders
        .where((r) =>
            reminderStatus(r, vehicle) == ReminderStatus.overdue ||
            reminderStatus(r, vehicle) == ReminderStatus.soon)
        .length;

    void openReminders() => Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => ReminderListScreen(vehicle: vehicle)));

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        // Header gradien
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.accentDeep, AppColors.bg],
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_greeting(),
                                style: const TextStyle(
                                    fontSize: 24,
                                    color: AppColors.textMuted,
                                    fontWeight: FontWeight.w500)),
                            Text(vehicle.name.toUpperCase(),
                                style: const TextStyle(
                                    fontSize: 30,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1)),
                            if (vehicle.plateNumber != null)
                              Text(vehicle.plateNumber!,
                                  style: const TextStyle(
                                      color: AppColors.textMuted)),
                          ],
                        ),
                      ),
                      IconSquareButton(
                        icon: Icons.notifications_none,
                        onTap: openReminders,
                        badge: alertCount == 0
                            ? null
                            : CircleAvatar(
                                radius: 10,
                                backgroundColor: AppColors.danger,
                                child: Text('$alertCount',
                                    style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700)),
                              ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Icon(
                    vehicle.type == VehicleType.car
                        ? Icons.directions_car_filled
                        : Icons.two_wheeler,
                    size: 120,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
          child: Column(
            children: [
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: OdometerCard(
                        vehicle: vehicle,
                        onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => AddEditVehicleScreen(
                                    vehicle: vehicle))),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        children: [
                          Expanded(
                            child: StatTile(
                              icon: Icons.local_gas_station_outlined,
                              value: avg == 0
                                  ? '-'
                                  : '${formatDecimal(avg)} km/L',
                              label: 'Efisiensi BBM',
                              onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) => const HistoryScreen(
                                          initialTab: HistoryTab.fuel))),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Expanded(
                            child: StatTile(
                              icon: Icons.account_balance_wallet_outlined,
                              value: formatRupiah(thisMonth),
                              label: 'Biaya bulan ini',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              UpcomingReminderCard(
                vehicle: vehicle,
                reminders: reminders,
                onTap: openReminders,
              ),
              const SizedBox(height: 12),
              ExpenseChartWidget(data: expenses),
              const SizedBox(height: 12),
              MenuRow(
                icon: Icons.build_outlined,
                title: 'Riwayat Servis',
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const HistoryScreen())),
              ),
              const SizedBox(height: 10),
              MenuRow(
                icon: Icons.local_gas_station_outlined,
                title: 'Riwayat BBM',
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) =>
                            const HistoryScreen(initialTab: HistoryTab.fuel))),
              ),
              const SizedBox(height: 10),
              MenuRow(
                icon: Icons.backup_outlined,
                title: 'Backup & Restore',
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const SettingsScreen())),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
