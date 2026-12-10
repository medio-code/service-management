import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/odometer_tracker.dart';
import '../../../../shared/widgets/common.dart';
import '../../../../shared/widgets/form_fields.dart';

/// Bottom sheet untuk mencatat odometer terbaru (tanpa form edit penuh).
Future<void> showUpdateOdometerSheet(BuildContext context, Vehicle vehicle) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _UpdateOdometerSheet(vehicle: vehicle),
  );
}

class _UpdateOdometerSheet extends ConsumerStatefulWidget {
  final Vehicle vehicle;
  const _UpdateOdometerSheet({required this.vehicle});

  @override
  ConsumerState<_UpdateOdometerSheet> createState() =>
      _UpdateOdometerSheetState();
}

class _UpdateOdometerSheetState extends ConsumerState<_UpdateOdometerSheet> {
  late final _odo = TextEditingController(
    text: widget.vehicle.currentOdometer.toString(),
  );
  final _form = GlobalKey<FormState>();
  DateTime _date = DateTime.now();
  bool _saving = false;

  @override
  void dispose() {
    _odo.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(vehicleRepositoryProvider)
          .recordOdometer(widget.vehicle.id, parseInt(_odo.text)!, date: _date);
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, 'Odometer diperbarui');
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, e.toString());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cur = widget.vehicle.currentOdometer;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Update odometer',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'Terakhir tercatat ${formatKm(cur)}',
              style: const TextStyle(color: AppColors.textMuted),
            ),
            const SizedBox(height: 16),
            AppTextField(
              controller: _odo,
              label: 'Odometer sekarang',
              numeric: true,
              suffix: 'km',
              required: true,
              extraValidator: (v) {
                final n = parseInt(v);
                if (n == null || n <= 0) return 'Harus lebih dari 0';
                if (n < cur) return 'Tidak boleh kurang dari ${formatKm(cur)}';
                return null;
              },
            ),
            const SizedBox(height: 14),
            DateField(
              label: 'Tanggal pembacaan',
              value: _date,
              lastDate: DateTime.now(),
              onChanged: (d) => setState(() => _date = d),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: const Text('Simpan'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kartu jarak tempuh: seminggu, sebulan, dan setahun terakhir.
class TravelDistanceCard extends ConsumerWidget {
  final Vehicle? vehicle;
  const TravelDistanceCard({super.key, required this.vehicle});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = vehicle;
    final readings = <OdoReading>[];
    if (v != null) {
      for (final l in ref.watch(odometerLogsProvider(v.id)).value ?? const []) {
        readings.add(OdoReading(l.readingDate, l.odometer));
      }
      for (final l in ref.watch(serviceLogsProvider(v.id)).value ?? const []) {
        readings.add(OdoReading(l.serviceDate, l.odometer));
      }
      for (final l in ref.watch(fuelLogsProvider(v.id)).value ?? const []) {
        readings.add(OdoReading(l.refuelDate, l.odometer));
      }
    }
    final now = DateTime.now();
    final res = {
      for (final p in TrackPeriod.values)
        p: OdometerTracker.distance(readings, p, now),
    };
    final maxKm = res.values.fold<int>(0, (m, r) => r.km > m ? r.km : m);
    final anyPartial = res.values.any((r) => r.hasData && r.partial);
    final hasData = res.values.any((r) => r.hasData);

    const labels = {
      TrackPeriod.week: 'Seminggu',
      TrackPeriod.month: 'Sebulan',
      TrackPeriod.year: 'Setahun',
    };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Jarak tempuh',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const Text(
            'Seberapa jauh kendaraan berjalan',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 14),
          for (final p in TrackPeriod.values) ...[
            _Row(
              label: labels[p]!,
              result: res[p]!,
              fraction: maxKm == 0 ? 0 : res[p]!.km / maxKm,
            ),
            if (p != TrackPeriod.year) const SizedBox(height: 12),
          ],
          const SizedBox(height: 10),
          Text(
            !hasData
                ? 'Belum cukup data. Tekan "Update odometer" atau catat servis/BBM.'
                : anyPartial
                ? '* dihitung sejak data pertama tercatat'
                : 'Dihitung dari catatan odometer, servis, dan BBM',
            style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final String label;
  final PeriodDistance result;
  final double fraction;
  const _Row({
    required this.label,
    required this.result,
    required this.fraction,
  });

  @override
  Widget build(BuildContext context) {
    final value = result.hasData
        ? '${formatNumber(result.km)} km${result.partial ? ' *' : ''}'
        : '-';
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(color: AppColors.textMuted),
              ),
            ),
            Text(
              value,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: result.hasData ? fraction.clamp(0.0, 1.0) : 0,
            minHeight: 6,
            backgroundColor: AppColors.surfaceHigh,
            color: AppColors.accent,
          ),
        ),
      ],
    );
  }
}
