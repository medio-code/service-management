import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/fuel_insights.dart';
import '../../../../core/utils/odometer_tracker.dart';
import '../../../../shared/widgets/common.dart';

List<FuelPoint> fuelPoints(List<FuelLog> logs) => [
  for (final l in logs)
    FuelPoint(
      date: l.refuelDate,
      pricePerLiter: l.pricePerLiter,
      liters: l.liters,
      totalCost: l.totalCost,
      type: l.fuelType,
    ),
];

/// Biaya BBM seminggu / sebulan / setahun terakhir beserta Rp per km.
class FuelCostCard extends ConsumerWidget {
  final Vehicle? vehicle;
  const FuelCostCard({super.key, required this.vehicle});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = vehicle;
    final fuels = v == null
        ? const <FuelLog>[]
        : ref.watch(fuelLogsProvider(v.id)).value ?? const <FuelLog>[];
    final readings = <OdoReading>[];
    if (v != null) {
      for (final l in ref.watch(odometerLogsProvider(v.id)).value ?? const []) {
        readings.add(OdoReading(l.readingDate, l.odometer));
      }
      for (final l in ref.watch(serviceLogsProvider(v.id)).value ?? const []) {
        readings.add(OdoReading(l.serviceDate, l.odometer));
      }
      for (final l in fuels) {
        readings.add(OdoReading(l.refuelDate, l.odometer));
      }
    }
    final pts = fuelPoints(fuels);
    final now = DateTime.now();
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
            'Biaya BBM',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const Text(
            'Pengeluaran bensin per periode',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 14),
          for (final p in TrackPeriod.values) ...[
            _CostRow(
              label: labels[p]!,
              result: FuelInsights.periodCost(pts, readings, p, now),
            ),
            if (p != TrackPeriod.year) const Divider(height: 20),
          ],
        ],
      ),
    );
  }
}

class _CostRow extends StatelessWidget {
  final String label;
  final FuelPeriodCost result;
  const _CostRow({required this.label, required this.result});

  @override
  Widget build(BuildContext context) {
    final detail = result.fills == 0
        ? 'Belum ada pengisian'
        : [
            '${formatDecimal(result.liters, 1)} L',
            '${result.fills}x isi',
            if (result.costPerKm != null)
              '${formatRupiah(result.costPerKm!)}/km',
          ].join(' · ');
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: AppColors.textMuted)),
              const SizedBox(height: 2),
              Text(
                detail,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        Text(
          formatRupiah(result.cost),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

/// Pemetaan harga per liter: terakhir, rata-rata, naik/turun, dan tren.
class FuelPriceCard extends ConsumerStatefulWidget {
  final Vehicle? vehicle;
  const FuelPriceCard({super.key, required this.vehicle});

  @override
  ConsumerState<FuelPriceCard> createState() => _FuelPriceCardState();
}

class _FuelPriceCardState extends ConsumerState<FuelPriceCard> {
  String? _type; // null = semua jenis

  @override
  Widget build(BuildContext context) {
    final v = widget.vehicle;
    final logs = v == null
        ? const <FuelLog>[]
        : ref.watch(fuelLogsProvider(v.id)).value ?? const <FuelLog>[];
    final pts = fuelPoints(logs);
    final present = <String>{
      for (final p in pts)
        if (FuelInsights.normalizeType(p.type) != null)
          FuelInsights.normalizeType(p.type)!,
    }.toList()..sort();
    if (_type != null && !present.contains(_type)) _type = null;
    final stats = FuelInsights.priceStats(pts, type: _type);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Harga BBM per liter',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const Text(
            'Dari harga yang kamu catat',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
          if (present.isNotEmpty) ...[
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final t in [null, ...present]) ...[
                    ChoiceChip(
                      label: Text(t ?? 'Semua'),
                      selected: _type == t,
                      onSelected: (_) => setState(() => _type = t),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (stats == null)
            const Text(
              'Belum ada data harga. Catat pengisian BBM dahulu.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            )
          else ...[
            _stats(stats),
            const SizedBox(height: 16),
            SizedBox(height: 120, child: _chart(stats)),
          ],
        ],
      ),
    );
  }

  Widget _stats(FuelPriceStats s) {
    final ch = s.change;
    final (txt, color) = ch == null
        ? ('pengisian pertama', AppColors.textMuted)
        : ch == 0
        ? ('tetap', AppColors.textMuted)
        : ch > 0
        ? ('naik ${formatRupiah(ch)}', AppColors.danger)
        : ('turun ${formatRupiah(-ch)}', AppColors.success);
    Widget col(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(formatRupiah(s.last),
                    style: const TextStyle(
                        fontSize: 28, fontWeight: FontWeight.w300)),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(txt,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: color, fontSize: 12)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            col('Rata-rata', formatRupiah(s.average.round())),
            col('Terendah', formatRupiah(s.min)),
            col('Tertinggi', formatRupiah(s.max)),
          ],
        ),
      ],
    );
  }

  Widget _chart(FuelPriceStats s) {
    final spots = [
      for (var i = 0; i < s.series.length; i++)
        FlSpot(i.toDouble(), s.series[i].pricePerLiter.toDouble()),
    ];
    final pad = ((s.max - s.min) * 0.3).clamp(200, 100000).toDouble();
    return LineChart(
      LineChartData(
        minY: s.min - pad,
        maxY: s.max + pad,
        minX: 0,
        maxX: spots.length == 1 ? 1 : (spots.length - 1).toDouble(),
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: const FlTitlesData(show: false),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (items) => [
              for (final t in items)
                LineTooltipItem(
                  '${formatRupiah(t.y.round())}\n'
                  '${formatDate(s.series[t.x.round().clamp(0, s.series.length - 1)].date)}',
                  const TextStyle(fontSize: 11),
                ),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: spots.length > 2,
            barWidth: 2.5,
            color: AppColors.accent,
            dotData: FlDotData(show: spots.length <= 12),
            belowBarData: BarAreaData(
              show: true,
              color: AppColors.accent.withValues(alpha: 0.08),
            ),
          ),
        ],
      ),
    );
  }
}
