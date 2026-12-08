import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/receipt_storage.dart';
import '../../../shared/widgets/common.dart';
import 'add_service_log_screen.dart';

class ServiceHistoryList extends ConsumerWidget {
  final Vehicle vehicle;
  final DateTime? month;
  const ServiceHistoryList({super.key, required this.vehicle, this.month});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(serviceLogsProvider(vehicle.id));
    return logs.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (all) {
        final list = month == null
            ? all
            : all
                  .where(
                    (l) =>
                        l.serviceDate.year == month!.year &&
                        l.serviceDate.month == month!.month,
                  )
                  .toList();
        if (list.isEmpty) {
          return const EmptyState(
            icon: Icons.build_circle_outlined,
            title: 'Belum ada riwayat servis',
            message: 'Belum ada servis yang dicatat untuk periode ini.',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (_, i) {
            final l = list[i];
            return AppCard(
              onTap: () => _showDetail(context, ref, l),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceHigh,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(_icon(l.category), color: AppColors.accent),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                        Text(
                          '${formatDate(l.serviceDate)} · ${formatKm(l.odometer)}',
                          style: const TextStyle(
                            color: AppColors.textMuted,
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

  static IconData _icon(String c) => switch (c) {
    ServiceCategory.routineService => Icons.oil_barrel_outlined,
    ServiceCategory.repair => Icons.build_outlined,
    ServiceCategory.sparePart => Icons.settings_outlined,
    ServiceCategory.taxAdmin => Icons.description_outlined,
    _ => Icons.receipt_long_outlined,
  };

  void _showDetail(BuildContext context, WidgetRef ref, ServiceLog l) {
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
                l.title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                ServiceCategory.label(l.category),
                style: const TextStyle(color: AppColors.textMuted),
              ),
              const SizedBox(height: 16),
              _row('Tanggal', formatDate(l.serviceDate)),
              _row('Odometer', formatKm(l.odometer)),
              _row('Biaya', formatRupiah(l.totalCost)),
              if (l.workshopName != null) _row('Bengkel', l.workshopName!),
              if (l.notes != null) _row('Catatan', l.notes!),
              if (l.receiptImagePath != null) ...[
                const SizedBox(height: 12),
                FutureBuilder<File>(
                  future: ReceiptStorage.resolve(l.receiptImagePath!),
                  builder: (_, snap) {
                    if (!snap.hasData || !snap.data!.existsSync()) {
                      return const Text(
                        'Foto struk tidak ditemukan',
                        style: TextStyle(color: AppColors.textMuted),
                      );
                    }
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(snap.data!),
                    );
                  },
                ),
              ],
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
                            builder: (_) => AddServiceLogScreen(
                              vehicle: vehicle,
                              existing: l,
                            ),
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
                          title: 'Hapus servis?',
                          message: '"${l.title}" akan dihapus permanen.',
                        );
                        if (!ok) return;
                        await ref.read(serviceRepositoryProvider).delete(l);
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

  static Widget _row(String k, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 90,
          child: Text(k, style: const TextStyle(color: AppColors.textMuted)),
        ),
        Expanded(child: Text(v)),
      ],
    ),
  );
}
