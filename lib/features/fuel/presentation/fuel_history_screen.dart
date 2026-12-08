import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/fuel_calculator.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/common.dart';
import 'add_fuel_log_screen.dart';

class FuelHistoryList extends ConsumerWidget {
  final Vehicle vehicle;
  final DateTime? month;
  const FuelHistoryList({super.key, required this.vehicle, this.month});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(fuelLogsProvider(vehicle.id));
    final results = {
      for (final r in ref.watch(fuelResultsProvider(vehicle.id))) r.logId: r,
    };
    return logs.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (all) {
        final list = month == null
            ? all
            : all
                  .where(
                    (l) =>
                        l.refuelDate.year == month!.year &&
                        l.refuelDate.month == month!.month,
                  )
                  .toList();
        if (list.isEmpty) {
          return const EmptyState(
            icon: Icons.local_gas_station_outlined,
            title: 'Belum ada catatan BBM',
            message: 'Belum ada pengisian yang dicatat untuk periode ini.',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (_, i) {
            final l = list[i];
            final res = results[l.id];
            return AppCard(
              onTap: () => _showDetail(context, ref, l, res),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceHigh,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.local_gas_station,
                      color: AppColors.accent,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${formatDecimal(l.liters)} L'
                          '${l.fuelType != null ? ' · ${l.fuelType}' : ''}'
                          '${l.isFullTank ? '' : ' (parsial)'}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                        Text(
                          '${formatDate(l.refuelDate)} · ${formatKm(l.odometer)}',
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                          ),
                        ),
                        if (res != null)
                          Text(
                            '${formatDecimal(res.kmPerLiter)} km/L · ${formatRupiah(res.costPerKm)}/km',
                            style: const TextStyle(
                              color: AppColors.success,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    formatRupiah(l.totalCost),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showDetail(
    BuildContext context,
    WidgetRef ref,
    FuelLog l,
    FuelConsumptionResult? res,
  ) {
    Widget row(String k, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(k, style: const TextStyle(color: AppColors.textMuted)),
          ),
          Expanded(child: Text(v)),
        ],
      ),
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${formatDecimal(l.liters)} L',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              row('Tanggal', formatDate(l.refuelDate)),
              row('Odometer', formatKm(l.odometer)),
              row('Harga/liter', formatRupiah(l.pricePerLiter)),
              row('Total', formatRupiah(l.totalCost)),
              row('Isi penuh', l.isFullTank ? 'Ya' : 'Tidak (parsial)'),
              if (l.fuelType != null) row('Jenis BBM', l.fuelType!),
              if (res != null)
                row(
                  'Konsumsi',
                  '${formatDecimal(res.kmPerLiter)} km/L · ${formatRupiah(res.costPerKm)}/km',
                ),
              if (l.notes != null) row('Catatan', l.notes!),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                AddFuelLogScreen(vehicle: vehicle, existing: l),
                          ),
                        );
                      },
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Ubah'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.danger,
                        minimumSize: const Size.fromHeight(52),
                      ),
                      onPressed: () async {
                        final ok = await confirmDialog(
                          ctx,
                          title: 'Hapus catatan BBM?',
                          message:
                              '${formatDate(l.refuelDate)} · ${formatDecimal(l.liters)} L',
                        );
                        if (!ok) return;
                        await ref.read(fuelRepositoryProvider).delete(l.id);
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Hapus'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
