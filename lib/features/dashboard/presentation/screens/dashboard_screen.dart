import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/fuel_calculator.dart';
import '../../../../shared/widgets/common.dart';
import '../../../fuel/presentation/add_fuel_log_screen.dart';
import '../../../garage/presentation/add_edit_vehicle_screen.dart';
import '../../../maintenance/presentation/add_service_log_screen.dart';
import '../../../reminders/presentation/add_reminder_screen.dart';
import '../../../maintenance/presentation/history_screen.dart';
import '../../../reminders/presentation/reminder_list_screen.dart';
import '../../../settings/presentation/settings_screen.dart';
import '../widgets/expense_chart_widget.dart';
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

  void _push(BuildContext context, Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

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
    final prevMonth = expenses[expenses.length - 2].total;
    final pending = reminders.where((r) => !r.isCompleted).toList();
    final alertCount = pending
        .where((r) =>
            reminderStatus(r, vehicle) == ReminderStatus.overdue ||
            reminderStatus(r, vehicle) == ReminderStatus.soon)
        .length;

    // Servis berbasis km terdekat -> progres odometer.
    Reminder? nextKm;
    for (final r in pending) {
      if (r.intervalKm == null || r.nextDueOdometer == null) continue;
      if (nextKm == null || r.nextDueOdometer! < nextKm.nextDueOdometer!) {
        nextKm = r;
      }
    }
    double? progress;
    String progressLabel = 'Belum ada pengingat berbasis km';
    if (nextKm != null) {
      final remain = nextKm.nextDueOdometer! - vehicle.currentOdometer;
      progress = (1 - remain / nextKm.intervalKm!).clamp(0.0, 1.0);
      progressLabel = remain <= 0
          ? '${nextKm.title} · terlewat ${formatKm(-remain)}'
          : '${nextKm.title} · ${formatKm(remain)} lagi';
    }

    void openReminders() =>
        _push(context, ReminderListScreen(vehicle: vehicle));

    final cardWidth = MediaQuery.sizeOf(context).width * 0.68;

    return ListView(
      padding: EdgeInsets.fromLTRB(
          20, MediaQuery.paddingOf(context).top + 16, 20, 120),
      children: [
        // Header
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Ringkasan',
                      style: TextStyle(
                          fontSize: 28, fontWeight: FontWeight.w600)),
                  Text('${_greeting()} · JejakKM',
                      style: const TextStyle(color: AppColors.textMuted)),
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
                              fontSize: 11, fontWeight: FontWeight.w700)),
                    ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Kartu ringkasan (geser ke samping)
        SizedBox(
          height: 144,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              SizedBox(
                width: cardWidth,
                child: _SummaryCard(
                  label: 'Biaya bulan ini',
                  value: formatRupiah(thisMonth),
                  delta: _deltaPercent(thisMonth, prevMonth),
                  // biaya naik = buruk
                  deltaUpIsGood: false,
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: cardWidth,
                child: _SummaryCard(
                  label: 'Efisiensi BBM',
                  value: avg == 0 ? '-' : formatDecimal(avg),
                  unit: avg == 0 ? null : 'km/L',
                  note: 'Isi penuh ke isi penuh',
                  onTap: () => _push(context,
                      const HistoryScreen(initialTab: HistoryTab.fuel)),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: cardWidth,
                child: _SummaryCard(
                  label: 'Pengingat aktif',
                  value: '${pending.length}',
                  statusText:
                      alertCount == 0 ? 'Semua aman' : '$alertCount perlu perhatian',
                  statusGood: alertCount == 0,
                  onTap: openReminders,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        _OdometerPanel(
          vehicle: vehicle,
          progress: progress,
          progressLabel: progressLabel,
          onService: () =>
              _push(context, AddServiceLogScreen(vehicle: vehicle)),
          onHistory: () => _push(context, const HistoryScreen()),
          onFuel: () => _push(context, AddFuelLogScreen(vehicle: vehicle)),
          onBackup: () => _push(context, const SettingsScreen()),
          onEdit: () =>
              _push(context, AddEditVehicleScreen(vehicle: vehicle)),
        ),
        const SizedBox(height: 16),

        _VehicleCard(
          vehicle: vehicle,
          onAdd: () => _push(context, const AddEditVehicleScreen()),
          onTap: () =>
              _push(context, AddEditVehicleScreen(vehicle: vehicle)),
        ),
        const SizedBox(height: 16),

        _ShortcutGrid(items: [
          _Shortcut(Icons.build_outlined, 'Servis',
              () => _push(context, AddServiceLogScreen(vehicle: vehicle))),
          _Shortcut(Icons.local_gas_station_outlined, 'BBM',
              () => _push(context, AddFuelLogScreen(vehicle: vehicle))),
          _Shortcut(Icons.notifications_active_outlined, 'Pengingat',
              () => _push(context, AddReminderScreen(vehicle: vehicle))),
          _Shortcut(Icons.history, 'Riwayat',
              () => _push(context, const HistoryScreen())),
          _Shortcut(Icons.local_gas_station, 'Riwayat BBM',
              () => _push(context,
                  const HistoryScreen(initialTab: HistoryTab.fuel))),
          _Shortcut(Icons.checklist, 'Daftar',
              () => _push(context, ReminderListScreen(vehicle: vehicle))),
          _Shortcut(Icons.directions_car_outlined, 'Kendaraan',
              () => _push(context, AddEditVehicleScreen(vehicle: vehicle))),
          _Shortcut(Icons.backup_outlined, 'Backup',
              () => _push(context, const SettingsScreen())),
        ]),
        const SizedBox(height: 16),

        UpcomingReminderCard(
          vehicle: vehicle,
          reminders: reminders,
          onTap: openReminders,
        ),
        const SizedBox(height: 16),

        ExpenseChartWidget(services: services, fuels: fuels),
        const SizedBox(height: 16),

        _RecentActivity(
          services: services,
          fuels: fuels,
          onAll: () => _push(context, const HistoryScreen()),
        ),
      ],
    );
  }
}

/// Selisih persen; null bila bulan lalu 0.
double? _deltaPercent(int now, int prev) =>
    prev == 0 ? null : (now - prev) / prev * 100;

class _SummaryCard extends StatelessWidget {
  final String label;
  final String value;
  final String? unit;
  final double? delta;
  final bool deltaUpIsGood;
  final String? note;
  final String? statusText;
  final bool statusGood;
  final VoidCallback? onTap;

  const _SummaryCard({
    required this.label,
    required this.value,
    this.unit,
    this.delta,
    this.deltaUpIsGood = true,
    this.note,
    this.statusText,
    this.statusGood = true,
    this.onTap,
  });

  Widget _chip({
    required IconData icon,
    required String text,
    required bool good,
  }) {
    final c = good ? AppColors.success : AppColors.danger;
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
              shape: BoxShape.circle, color: c.withValues(alpha: 0.15)),
          child: Icon(icon, size: 16, color: c),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c, fontWeight: FontWeight.w500)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget? footer;
    if (delta != null) {
      final up = delta! >= 0;
      footer = _chip(
        icon: up ? Icons.north_east : Icons.south_west,
        text: '${up ? '+' : ''}${formatDecimal(delta!, 1)}% vs bulan lalu',
        good: up == deltaUpIsGood,
      );
    } else if (statusText != null) {
      footer = _chip(
        icon: statusGood ? Icons.check : Icons.priority_high,
        text: statusText!,
        good: statusGood,
      );
    } else if (note != null) {
      footer = Text(note!,
          style: const TextStyle(color: AppColors.textMuted, fontSize: 12));
    }

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  color: AppColors.textMuted, fontSize: 15)),
          const Spacer(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(value,
                      style: const TextStyle(
                          fontSize: 30, fontWeight: FontWeight.w500)),
                ),
              ),
              if (unit != null) ...[
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Text(unit!,
                      style: const TextStyle(color: AppColors.textMuted)),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(height: 30, child: footer ?? const SizedBox.shrink()),
        ],
      ),
    );
  }
}

class _GlassButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _GlassButton(
      {required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.05),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          height: 50,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18),
              const SizedBox(width: 8),
              Flexible(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w500)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Panel odometer (analog "Available Balance"): angka besar, pemilih
/// kendaraan, progres servis, dan tombol aksi.
class _OdometerPanel extends ConsumerWidget {
  final Vehicle vehicle;
  final double? progress;
  final String progressLabel;
  final VoidCallback onService, onHistory, onFuel, onBackup, onEdit;

  const _OdometerPanel({
    required this.vehicle,
    required this.progress,
    required this.progressLabel,
    required this.onService,
    required this.onHistory,
    required this.onFuel,
    required this.onBackup,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehicles = ref.watch(vehiclesProvider).value ?? const <Vehicle>[];
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF16161D), Color(0xFF14141C), Color(0xFF2E1F6B)],
          stops: [0, 0.5, 1],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('Odometer',
                    style: TextStyle(
                        color: AppColors.textMuted, fontSize: 17)),
              ),
              PopupMenuButton<int>(
                enabled: vehicles.length > 1,
                onSelected: (id) =>
                    ref.read(vehicleRepositoryProvider).setActive(id),
                itemBuilder: (_) => [
                  for (final v in vehicles)
                    PopupMenuItem(value: v.id, child: Text(v.name)),
                ],
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        vehicle.type == VehicleType.car
                            ? Icons.directions_car_filled
                            : Icons.two_wheeler,
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 120),
                        child: Text(vehicle.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                const TextStyle(fontWeight: FontWeight.w500)),
                      ),
                      if (vehicles.length > 1)
                        const Icon(Icons.expand_more, size: 18),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(formatNumber(vehicle.currentOdometer),
                      style: const TextStyle(
                          fontSize: 44, fontWeight: FontWeight.w300)),
                ),
              ),
              const SizedBox(width: 8),
              const Padding(
                padding: EdgeInsets.only(bottom: 9),
                child: Text('km',
                    style: TextStyle(color: AppColors.textMuted)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress ?? 0,
              minHeight: 6,
              backgroundColor: Colors.white.withValues(alpha: 0.08),
              valueColor: const AlwaysStoppedAnimation(AppColors.accent),
            ),
          ),
          const SizedBox(height: 8),
          Text(progressLabel,
              style:
                  const TextStyle(color: AppColors.textMuted, fontSize: 12)),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _GlassButton(
                    icon: Icons.build_outlined,
                    label: 'Catat Servis',
                    onTap: onService),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _GlassButton(
                    icon: Icons.history, label: 'Riwayat', onTap: onHistory),
              ),
              const SizedBox(width: 10),
              PopupMenuButton<String>(
                onSelected: (a) {
                  switch (a) {
                    case 'fuel':
                      onFuel();
                    case 'backup':
                      onBackup();
                    case 'edit':
                      onEdit();
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'fuel', child: Text('Catat BBM')),
                  PopupMenuItem(value: 'edit', child: Text('Ubah kendaraan')),
                  PopupMenuItem(value: 'backup', child: Text('Backup')),
                ],
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Icon(Icons.more_vert),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Kartu kendaraan (analog "My Card").
class _VehicleCard extends StatelessWidget {
  final Vehicle vehicle;
  final VoidCallback onAdd, onTap;
  const _VehicleCard(
      {required this.vehicle, required this.onAdd, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final sub = [vehicle.brandModel, vehicle.year?.toString()]
        .whereType<String>()
        .join(' · ');
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('Kendaraanku',
                    style: TextStyle(
                        color: AppColors.textMuted, fontSize: 17)),
              ),
              InkWell(
                onTap: onAdd,
                borderRadius: BorderRadius.circular(20),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.add, size: 26),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: onTap,
            child: Container(
              height: 170,
              padding: const EdgeInsets.all(18),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.border),
                gradient: const LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [Color(0xFF22222C), Color(0xFF111117)],
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    right: -20,
                    bottom: -14,
                    child: Icon(
                      vehicle.type == VehicleType.car
                          ? Icons.directions_car_filled
                          : Icons.two_wheeler,
                      size: 130,
                      color: Colors.white.withValues(alpha: 0.07),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 7),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: const Text('Aktif',
                                style: TextStyle(fontSize: 13)),
                          ),
                          const Spacer(),
                          Text(VehicleType.label(vehicle.type),
                              style: const TextStyle(
                                  color: AppColors.textMuted, fontSize: 13)),
                        ],
                      ),
                      const Spacer(),
                      if (sub.isNotEmpty)
                        Text(sub,
                            style: const TextStyle(
                                color: AppColors.textMuted, fontSize: 13)),
                      const SizedBox(height: 2),
                      Text(vehicle.plateNumber ?? vehicle.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 28, fontWeight: FontWeight.w500)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Shortcut {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _Shortcut(this.icon, this.label, this.onTap);
}

/// Grid pintasan 4 kolom (analog "All Activity").
class _ShortcutGrid extends StatelessWidget {
  final List<_Shortcut> items;
  const _ShortcutGrid({required this.items});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Semua Aktivitas',
              style: TextStyle(color: AppColors.textMuted, fontSize: 17)),
          const SizedBox(height: 16),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 4,
            crossAxisSpacing: 8,
            childAspectRatio: 0.82,
            children: [
              for (final it in items)
                GestureDetector(
                  onTap: it.onTap,
                  behavior: HitTestBehavior.opaque,
                  child: Column(
                    children: [
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceHigh,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Icon(it.icon, size: 24),
                      ),
                      const SizedBox(height: 8),
                      Text(it.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: AppColors.textMuted, fontSize: 12)),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

IconData _categoryIcon(String c) => switch (c) {
      ServiceCategory.routineService => Icons.oil_barrel_outlined,
      ServiceCategory.repair => Icons.build_outlined,
      ServiceCategory.sparePart => Icons.settings_outlined,
      ServiceCategory.taxAdmin => Icons.description_outlined,
      _ => Icons.receipt_long_outlined,
    };

class _Activity {
  final DateTime date;
  final IconData icon;
  final String title;
  final String subtitle;
  final int amount;
  const _Activity(this.date, this.icon, this.title, this.subtitle, this.amount);
}

/// Aktivitas terbaru gabungan servis + BBM (analog "Recent Activity").
class _RecentActivity extends StatelessWidget {
  final List<ServiceLog> services;
  final List<FuelLog> fuels;
  final VoidCallback onAll;
  const _RecentActivity(
      {required this.services, required this.fuels, required this.onAll});

  @override
  Widget build(BuildContext context) {
    final items = <_Activity>[
      for (final l in services)
        _Activity(l.serviceDate, _categoryIcon(l.category), l.title,
            'Servis · ${formatKm(l.odometer)}', l.totalCost),
      for (final l in fuels)
        _Activity(
            l.refuelDate,
            Icons.local_gas_station_outlined,
            'Isi BBM',
            '${formatDecimal(l.liters)} L · ${formatKm(l.odometer)}',
            l.totalCost),
    ]..sort((a, b) => b.date.compareTo(a.date));

    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('Aktivitas Terbaru',
                    style: TextStyle(
                        color: AppColors.textMuted, fontSize: 17)),
              ),
              TextButton(onPressed: onAll, child: const Text('Lihat semua')),
            ],
          ),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text('Belum ada aktivitas',
                    style: TextStyle(color: AppColors.textMuted)),
              ),
            )
          else
            for (final a in items.take(6))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.surfaceHigh,
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Icon(a.icon, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w500, fontSize: 15)),
                          Text(a.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: AppColors.textMuted, fontSize: 12)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(formatRupiah(a.amount),
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 15)),
                        Text(formatDate(a.date),
                            style: const TextStyle(
                                color: AppColors.textMuted, fontSize: 11)),
                      ],
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
