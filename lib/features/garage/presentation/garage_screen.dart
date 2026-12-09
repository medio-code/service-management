import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/common.dart';
import 'add_edit_vehicle_screen.dart';

class GarageScreen extends ConsumerWidget {
  const GarageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehicles = ref.watch(vehiclesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Garasi')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => const AddEditVehicleScreen())),
        icon: const Icon(Icons.add),
        label: const Text('Kendaraan'),
      ),
      body: vehicles.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (list) {
          if (list.isEmpty) {
            return EmptyState(
              icon: Icons.directions_car_outlined,
              title: 'Garasi masih kosong',
              message: 'Tambahkan mobil atau motor pertamamu.',
              actionLabel: 'Tambah Kendaraan',
              onAction: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const AddEditVehicleScreen())),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (_, i) => _VehicleCard(vehicle: list[i]),
          );
        },
      ),
    );
  }
}

class _VehicleCard extends ConsumerWidget {
  final Vehicle vehicle;
  const _VehicleCard({required this.vehicle});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(vehicleRepositoryProvider);
    final v = vehicle;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: v.isActive
              ? [const Color(0xFF2E2E32), const Color(0xFF151516)]
              : [AppColors.surfaceHigh, AppColors.surface],
        ),
        border: Border.all(
            color: v.isActive ? AppColors.accent : AppColors.border),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                v.type == VehicleType.car
                    ? Icons.directions_car_filled
                    : Icons.two_wheeler,
                size: 34,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(v.name,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w700)),
                    Text(
                      [v.plateNumber, v.brandModel, v.year?.toString()]
                          .whereType<String>()
                          .join(' · '),
                      style: const TextStyle(color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (a) async {
                  switch (a) {
                    case 'edit':
                      Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) =>
                                  AddEditVehicleScreen(vehicle: v)));
                    case 'recalc':
                      final odo = await repo.recalculateOdometer(v.id);
                      if (context.mounted) {
                        showSnack(context,
                            'Odometer dihitung ulang: ${formatKm(odo)}');
                      }
                    case 'delete':
                      final ok = await confirmDialog(context,
                          title: 'Hapus ${v.name}?',
                          message:
                              'Seluruh riwayat servis, BBM, dan pengingat kendaraan ini ikut terhapus.');
                      if (ok) await repo.delete(v.id);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Ubah')),
                  PopupMenuItem(
                      value: 'recalc', child: Text('Hitung ulang odometer')),
                  PopupMenuItem(value: 'delete', child: Text('Hapus')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Text(formatKm(v.currentOdometer),
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.w700)),
              const Spacer(),
              if (v.isActive)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text('Aktif',
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.onAccent)),
                )
              else
                OutlinedButton(
                  onPressed: () => repo.setActive(v.id),
                  child: const Text('Jadikan aktif'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
