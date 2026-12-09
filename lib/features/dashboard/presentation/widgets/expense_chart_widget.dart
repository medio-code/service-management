import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/common.dart';
import '../../../../shared/widgets/form_fields.dart';

/// Total biaya servis dan BBM per bulan untuk [months] bulan terakhir.
class MonthlyExpense {
  final DateTime month;
  final int service;
  final int fuel;
  const MonthlyExpense(this.month, this.service, this.fuel);
  int get total => service + fuel;
}

List<MonthlyExpense> computeMonthlyExpenses(
  List<ServiceLog> services,
  List<FuelLog> fuels, {
  int months = 6,
  DateTime? now,
}) {
  now ??= DateTime.now();
  return [
    for (var i = months - 1; i >= 0; i--)
      () {
        final m = DateTime(now!.year, now.month - i);
        bool same(DateTime d) => d.year == m.year && d.month == m.month;
        return MonthlyExpense(
          m,
          services
              .where((l) => same(l.serviceDate))
              .fold(0, (s, l) => s + l.totalCost),
          fuels
              .where((l) => same(l.refuelDate))
              .fold(0, (s, l) => s + l.totalCost),
        );
      }(),
  ];
}

/// Singkat: 1.500.000 -> "1,5jt", 250.000 -> "250rb".
String compactRupiah(num v) {
  if (v >= 1000000) {
    final x = v / 1000000;
    return '${x == x.roundToDouble() ? x.round() : x.toStringAsFixed(1).replaceAll('.', ',')}jt';
  }
  if (v >= 1000) return '${(v / 1000).round()}rb';
  return v.round().toString();
}

class ExpenseChartWidget extends StatefulWidget {
  final List<ServiceLog> services;
  final List<FuelLog> fuels;
  const ExpenseChartWidget(
      {super.key, required this.services, required this.fuels});

  @override
  State<ExpenseChartWidget> createState() => _ExpenseChartWidgetState();
}

class _ExpenseChartWidgetState extends State<ExpenseChartWidget> {
  int _months = 6;

  static const _short = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

  @override
  Widget build(BuildContext context) {
    final data =
        computeMonthlyExpenses(widget.services, widget.fuels, months: _months);
    final maxY = data.fold<int>(0, (m, e) => e.total > m ? e.total : m);
    final hasData = maxY > 0;
    final total = data.fold<int>(0, (s, e) => s + e.total);
    final interval = hasData ? (maxY * 1.15 / 4) : 1.0;

    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('Pengeluaran',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
              ),
              SizedBox(
                width: 150,
                child: PillSegments<int>(
                  options: const [(6, '6 bln'), (12, '12 bln')],
                  value: _months,
                  onChanged: (v) => setState(() => _months = v),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(formatRupiah(total),
              style:
                  const TextStyle(fontSize: 28, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Row(children: const [
            _Legend(color: AppColors.accent, label: 'Servis'),
            SizedBox(width: 16),
            _Legend(color: AppColors.accentSoft, label: 'BBM'),
          ]),
          const SizedBox(height: 16),
          SizedBox(
            height: 190,
            child: !hasData
                ? const Center(
                    child: Text('Belum ada pengeluaran',
                        style: TextStyle(color: AppColors.textMuted)))
                : BarChart(
                    BarChartData(
                      maxY: maxY * 1.15,
                      gridData: FlGridData(
                        drawVerticalLine: false,
                        horizontalInterval: interval,
                        getDrawingHorizontalLine: (_) => const FlLine(
                            color: AppColors.border, strokeWidth: 1),
                      ),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(),
                        rightTitles: const AxisTitles(),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 40,
                            interval: interval,
                            getTitlesWidget: (v, meta) => v == meta.max
                                ? const SizedBox.shrink()
                                : Text(compactRupiah(v),
                                    style: const TextStyle(
                                        color: AppColors.textMuted,
                                        fontSize: 10)),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 24,
                            getTitlesWidget: (v, meta) => Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                _short[data[v.toInt()].month.month - 1],
                                style: const TextStyle(
                                    color: AppColors.textMuted, fontSize: 10),
                              ),
                            ),
                          ),
                        ),
                      ),
                      barTouchData: BarTouchData(
                        touchTooltipData: BarTouchTooltipData(
                          getTooltipColor: (_) => AppColors.surfaceHigh,
                          getTooltipItem: (group, gi, rod, ri) {
                            final e = data[group.x];
                            return BarTooltipItem(
                              '${formatMonthYear(e.month)}\n'
                              'Servis ${formatRupiah(e.service)}\n'
                              'BBM ${formatRupiah(e.fuel)}',
                              const TextStyle(
                                  color: AppColors.text, fontSize: 12),
                            );
                          },
                        ),
                      ),
                      barGroups: [
                        for (var i = 0; i < data.length; i++)
                          BarChartGroupData(x: i, barRods: [
                            BarChartRodData(
                              toY: data[i].total.toDouble(),
                              width: _months == 6 ? 24 : 12,
                              borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(6)),
                              rodStackItems: [
                                BarChartRodStackItem(
                                    0,
                                    data[i].service.toDouble(),
                                    AppColors.accent),
                                BarChartRodStackItem(
                                    data[i].service.toDouble(),
                                    data[i].total.toDouble(),
                                    AppColors.accentSoft),
                              ],
                            ),
                          ]),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  const _Legend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) => Row(children: [
        Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
      ]);
}
