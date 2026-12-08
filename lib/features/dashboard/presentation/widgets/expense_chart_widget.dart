import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/common.dart';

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

class ExpenseChartWidget extends StatelessWidget {
  final List<MonthlyExpense> data;
  const ExpenseChartWidget({super.key, required this.data});

  static const _short = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

  @override
  Widget build(BuildContext context) {
    final maxY = data.fold<int>(0, (m, e) => e.total > m ? e.total : m);
    final hasData = maxY > 0;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Pengeluaran 6 bulan',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Row(children: const [
            _Legend(color: AppColors.accent, label: 'Servis'),
            SizedBox(width: 16),
            _Legend(color: AppColors.warning, label: 'BBM'),
          ]),
          const SizedBox(height: 16),
          SizedBox(
            height: 160,
            child: !hasData
                ? const Center(
                    child: Text('Belum ada pengeluaran',
                        style: TextStyle(color: AppColors.textMuted)))
                : BarChart(
                    BarChartData(
                      maxY: maxY * 1.15,
                      gridData: const FlGridData(show: false),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        leftTitles: const AxisTitles(),
                        topTitles: const AxisTitles(),
                        rightTitles: const AxisTitles(),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 24,
                            getTitlesWidget: (v, meta) => Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                _short[data[v.toInt()].month.month - 1],
                                style: const TextStyle(
                                    color: AppColors.textMuted, fontSize: 11),
                              ),
                            ),
                          ),
                        ),
                      ),
                      barTouchData: BarTouchData(
                        touchTooltipData: BarTouchTooltipData(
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
                              width: 22,
                              borderRadius: BorderRadius.circular(6),
                              rodStackItems: [
                                BarChartRodStackItem(0,
                                    data[i].service.toDouble(), AppColors.accent),
                                BarChartRodStackItem(
                                    data[i].service.toDouble(),
                                    data[i].total.toDouble(),
                                    AppColors.warning),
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
