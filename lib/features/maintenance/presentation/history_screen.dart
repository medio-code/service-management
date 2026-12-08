import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/form_fields.dart';
import '../../fuel/presentation/fuel_history_screen.dart';
import 'service_history_screen.dart';

enum HistoryTab { service, fuel }

class HistoryScreen extends ConsumerStatefulWidget {
  final HistoryTab initialTab;
  const HistoryScreen({super.key, this.initialTab = HistoryTab.service});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  late HistoryTab _tab = widget.initialTab;
  DateTime? _month; // null = semua

  @override
  Widget build(BuildContext context) {
    final vehicle = ref.watch(activeVehicleProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat')),
      body: vehicle == null
          ? const EmptyState(
              icon: Icons.history,
              title: 'Belum ada kendaraan',
              message: 'Tambahkan kendaraan di Garasi untuk mulai mencatat.',
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${vehicle.name} · ${vehicle.plateNumber ?? ''}',
                        style: const TextStyle(color: AppColors.textMuted),
                      ),
                      const SizedBox(height: 12),
                      PillSegments<HistoryTab>(
                        options: const [
                          (HistoryTab.service, 'Servis'),
                          (HistoryTab.fuel, 'BBM'),
                        ],
                        value: _tab,
                        onChanged: (t) => setState(() => _tab = t),
                      ),
                      const SizedBox(height: 12),
                      _MonthFilter(
                        vehicleId: vehicle.id,
                        tab: _tab,
                        value: _month,
                        onChanged: (m) => setState(() => _month = m),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _tab == HistoryTab.service
                      ? ServiceHistoryList(vehicle: vehicle, month: _month)
                      : FuelHistoryList(vehicle: vehicle, month: _month),
                ),
              ],
            ),
    );
  }
}

class _MonthFilter extends ConsumerWidget {
  final int vehicleId;
  final HistoryTab tab;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;

  const _MonthFilter({
    required this.vehicleId,
    required this.tab,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dates = tab == HistoryTab.service
        ? (ref.watch(serviceLogsProvider(vehicleId)).value ?? const []).map(
            (l) => l.serviceDate,
          )
        : (ref.watch(fuelLogsProvider(vehicleId)).value ?? const []).map(
            (l) => l.refuelDate,
          );
    final months = {for (final d in dates) DateTime(d.year, d.month)}.toList()
      ..sort((a, b) => b.compareTo(a));

    // Bulan terpilih yang tidak ada pada tab ini dianggap "Semua".
    final selected = months.contains(value) ? value : null;

    return DropdownButtonFormField<DateTime?>(
      key: ValueKey('$tab-$selected'),
      initialValue: selected,
      isExpanded: true,
      decoration: const InputDecoration(
        prefixIcon: Icon(Icons.calendar_month_outlined),
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      items: [
        const DropdownMenuItem<DateTime?>(
          value: null,
          child: Text('Semua periode'),
        ),
        for (final m in months)
          DropdownMenuItem<DateTime?>(
            value: m,
            child: Text(formatMonthYear(m)),
          ),
      ],
      onChanged: onChanged,
    );
  }
}
