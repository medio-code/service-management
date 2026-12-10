import 'package:material_ui/material_ui.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/common.dart';
import '../../../reminders/presentation/reminder_list_screen.dart';

class UpcomingReminderCard extends StatelessWidget {
  final Vehicle? vehicle;
  final List<Reminder> reminders;
  final VoidCallback onTap;

  const UpcomingReminderCard({
    super.key,
    required this.vehicle,
    required this.reminders,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Terlewat > segera > aman; maksimal 3.
    final v = vehicle;
    final pending = v == null
        ? <Reminder>[]
        : (reminders.where((r) => !r.isCompleted).toList()
          ..sort((a, b) => reminderStatus(a, v)
              .index
              .compareTo(reminderStatus(b, v).index)));
    final top = pending.take(3).toList();

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Expanded(
                child: Text('Pengingat terdekat',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
              Icon(Icons.chevron_right, color: AppColors.textMuted),
            ],
          ),
          const SizedBox(height: 10),
          if (top.isEmpty)
            const Text('Tidak ada pengingat aktif.',
                style: TextStyle(color: AppColors.textMuted))
          else
            for (final r in top)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Icon(Icons.circle,
                        size: 10, color: _color(reminderStatus(r, v!))),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Text(r.title,
                            maxLines: 1, overflow: TextOverflow.ellipsis)),
                    Text(reminderSummary(r, v),
                        style: TextStyle(
                            color: _color(reminderStatus(r, v)),
                            fontSize: 12)),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  static Color _color(ReminderStatus s) => switch (s) {
        ReminderStatus.overdue => AppColors.danger,
        ReminderStatus.soon => AppColors.warning,
        _ => AppColors.success,
      };
}
