import 'package:material_ui/material_ui.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/common.dart';

class OdometerCard extends StatelessWidget {
  final Vehicle vehicle;
  final VoidCallback onTap;
  const OdometerCard({super.key, required this.vehicle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('Odometer',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textMuted),
            ],
          ),
          const Text('Total jarak tempuh tercatat',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
          const SizedBox(height: 28),
          Text(formatNumber(vehicle.currentOdometer),
              style: const TextStyle(
                  fontSize: 38, fontWeight: FontWeight.w700, height: 1)),
          const Text('km',
              style: TextStyle(color: AppColors.textMuted, fontSize: 16)),
          const SizedBox(height: 20),
          Text(
              vehicle.type == 'CAR' ? 'Mobil' : 'Motor',
              style: const TextStyle(color: AppColors.accent)),
        ],
      ),
    );
  }
}

class StatTile extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final VoidCallback? onTap;
  const StatTile({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.accent),
          const SizedBox(height: 14),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w700)),
          ),
          Text(label,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
        ],
      ),
    );
  }
}
