import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/common.dart';
import '../../maintenance/presentation/add_service_log_screen.dart';
import '../data/reminder_repository.dart';
import 'add_reminder_screen.dart';

enum ReminderStatus { overdue, soon, ok, done }

/// Status pengingat terhadap odometer & tanggal saat ini.
ReminderStatus reminderStatus(Reminder r, Vehicle v, [DateTime? now]) {
  if (r.isCompleted) return ReminderStatus.done;
  now ??= DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  var overdue = false;
  var soon = false;
  if (r.nextDueOdometer != null) {
    final remain = r.nextDueOdometer! - v.currentOdometer;
    if (remain <= 0) overdue = true;
    if (remain <= AppConstants.odometerWarningKm) soon = true;
  }
  if (r.nextDueDate != null) {
    final d = r.nextDueDate!;
    final days = DateTime(d.year, d.month, d.day).difference(today).inDays;
    if (days < 0) overdue = true;
    if (days <= 7) soon = true;
  }
  if (overdue) return ReminderStatus.overdue;
  return soon ? ReminderStatus.soon : ReminderStatus.ok;
}

/// Teks sisa jarak/hari singkat untuk satu reminder.
String reminderSummary(Reminder r, Vehicle v) {
  final parts = <String>[];
  if (r.nextDueOdometer != null) {
    final remain = r.nextDueOdometer! - v.currentOdometer;
    parts.add(
      remain <= 0 ? 'lewat ${formatKm(-remain)}' : 'sisa ${formatKm(remain)}',
    );
  }
  if (r.nextDueDate != null) {
    final now = DateTime.now();
    final d = r.nextDueDate!;
    final days = DateTime(
      d.year,
      d.month,
      d.day,
    ).difference(DateTime(now.year, now.month, now.day)).inDays;
    parts.add(
      days < 0
          ? 'lewat sejak ${formatDate(d)}'
          : days == 0
          ? 'jatuh tempo hari ini'
          : 'jatuh tempo ${formatDate(d)}',
    );
  }
  return parts.join(' · ');
}

class ReminderListScreen extends ConsumerWidget {
  final Vehicle vehicle;
  const ReminderListScreen({super.key, required this.vehicle});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Ambil data kendaraan terbaru (odometer bisa berubah).
    final v = ref.watch(activeVehicleProvider).value ?? vehicle;
    final reminders = ref.watch(remindersProvider(vehicle.id));

    return Scaffold(
      appBar: AppBar(title: const Text('Pengingat')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => AddReminderScreen(vehicle: v)),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Pengingat'),
      ),
      body: reminders.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (list) {
          if (list.isEmpty) {
            return const EmptyState(
              icon: Icons.notifications_none,
              title: 'Belum ada pengingat',
              message: 'Buat pengingat servis berkala atau pajak tahunan.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (_, i) => _ReminderTile(reminder: list[i], vehicle: v),
          );
        },
      ),
    );
  }
}

class _ReminderTile extends ConsumerWidget {
  final Reminder reminder;
  final Vehicle vehicle;
  const _ReminderTile({required this.reminder, required this.vehicle});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = reminder;
    final status = reminderStatus(r, vehicle);
    final (label, color) = switch (status) {
      ReminderStatus.overdue => ('Terlewat', AppColors.danger),
      ReminderStatus.soon => ('Segera', AppColors.warning),
      ReminderStatus.ok => ('Aman', AppColors.success),
      ReminderStatus.done => ('Selesai', AppColors.textMuted),
    };
    final recurring = ReminderRepository.isRecurring(r);
    final rule = recurring
        ? 'Berulang: ${[if (r.intervalKm != null) 'tiap ${formatKm(r.intervalKm!)}', if (r.intervalMonths != null) 'tiap ${formatPeriod(r.intervalMonths!)}' else if (r.intervalDays != null) 'tiap ${r.intervalDays} hari'].join(' / ')}'
        : 'Sekali pakai';
    final repo = ref.read(reminderRepositoryProvider);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  r.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (a) async {
                  switch (a) {
                    case 'service':
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AddServiceLogScreen(
                            vehicle: vehicle,
                            linkedReminder: r,
                          ),
                        ),
                      );
                    case 'done':
                      await repo.markDone(r.id);
                    case 'delete':
                      final ok = await confirmDialog(
                        context,
                        title: 'Hapus pengingat?',
                        message: '"${r.title}" akan dihapus.',
                      );
                      if (ok) await repo.delete(r.id);
                  }
                },
                itemBuilder: (_) => [
                  if (!r.isCompleted) ...const [
                    PopupMenuItem(
                      value: 'service',
                      child: Text('Catat servis'),
                    ),
                    PopupMenuItem(value: 'done', child: Text('Tandai selesai')),
                  ],
                  const PopupMenuItem(value: 'delete', child: Text('Hapus')),
                ],
              ),
            ],
          ),
          Text(
            rule,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 10),
          if (!r.isCompleted)
            Text(
              reminderSummary(r, vehicle),
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
          if (r.nextDueOdometer != null || r.nextDueDate != null)
            Text(
              'Target: ${[if (r.nextDueOdometer != null) formatKm(r.nextDueOdometer!), if (r.nextDueDate != null) formatDate(r.nextDueDate!)].join(' / ')}',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
        ],
      ),
    );
  }
}
