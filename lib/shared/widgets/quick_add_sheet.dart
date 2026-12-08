import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../features/fuel/presentation/add_fuel_log_screen.dart';
import '../../features/garage/presentation/add_edit_vehicle_screen.dart';
import '../../features/maintenance/presentation/add_service_log_screen.dart';
import '../../features/reminders/presentation/add_reminder_screen.dart';
import 'common.dart';

/// Sheet aksi cepat dari tombol tengah bottom nav.
Future<void> showQuickAddSheet(BuildContext context, WidgetRef ref) async {
  final vehicle = ref.read(activeVehicleProvider).value;

  if (vehicle == null) {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => const AddEditVehicleScreen()));
    return;
  }

  void go(Widget screen) {
    Navigator.pop(context);
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  await showModalBottomSheet(
    context: context,
    builder: (_) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Tambah catatan',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            Text(vehicle.name,
                style: const TextStyle(color: Color(0xFF9A9AA0))),
            const SizedBox(height: 16),
            MenuRow(
              icon: Icons.build_outlined,
              title: 'Catat Servis',
              subtitle: 'Servis, perbaikan, pajak, suku cadang',
              onTap: () => go(AddServiceLogScreen(vehicle: vehicle)),
            ),
            const SizedBox(height: 10),
            MenuRow(
              icon: Icons.local_gas_station_outlined,
              title: 'Catat BBM',
              subtitle: 'Pengisian bahan bakar',
              onTap: () => go(AddFuelLogScreen(vehicle: vehicle)),
            ),
            const SizedBox(height: 10),
            MenuRow(
              icon: Icons.notifications_active_outlined,
              title: 'Tambah Pengingat',
              subtitle: 'Berulang atau sekali pakai',
              onTap: () => go(AddReminderScreen(vehicle: vehicle)),
            ),
          ],
        ),
      ),
    ),
  );
}
