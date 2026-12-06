import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../services/insights.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});
  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  int period = 1; // 0 неделя, 1 месяц, 2 год

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final t = s.t;
    final now = DateTime.now();
    final from = switch (period) {
      0 => DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6)),
      1 => DateTime(now.year, now.month),
      _ => DateTime(now.year),
    };
    final list = s.txs.where((x) => !x.date.isBefore(from));
    final byCat = Stats.byCat(list);
    final total = byCat.values.fold<double>(0, (a, b) => a + b);
    final dark = Theme.of(context).brightness == Brightness.dark;
    Color colorOf(String k) {
      final c = catOf(k).color;
      return dark ? Color.lerp(c, Colors.white, .2)! : c;
    }

    // Столбики: последние 6 месяцев
    final months = t('months_short').split(',');
    final bars = <(String, double, double)>[];
    for (var i = 5; i >= 0; i--) {
      final m = DateTime(now.year, now.month - i);
      final l = s.stats.inMonth(m.year, m.month);
      bars.add((months[m.month - 1], Stats.sumInc(l), Stats.sumExp(l)));
    }
    final maxBar = bars.fold<double>(1, (a, b) => [a, b.$2, b.$3].reduce((x, y) => x > y ? x : y));

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Text(t('analytics'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 26)),
          const SizedBox(height: 14),
          Segmented(labels: [t('week'), t('month'), t('year')], value: period, onChanged: (v) => setState(() => period = v)),
          const SizedBox(height: 12),
          QCard(
            child: total == 0
                ? SizedBox(height: 120, child: Center(child: Text(t('no_data'), style: TextStyle(color: context.q.muted))))
                : Row(children: [
                    SizedBox(
                      width: 150,
                      height: 150,
                      child: Stack(alignment: Alignment.center, children: [
                        PieChart(PieChartData(
                          sectionsSpace: 2,
                          centerSpaceRadius: 46,
                          startDegreeOffset: -90,
                          sections: [
                            for (final e in byCat.entries)
                              PieChartSectionData(value: e.value, color: colorOf(e.key), radius: 20, showTitle: false),
                          ],
                        )),
                        Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(t('expenses'), style: TextStyle(color: context.q.muted, fontSize: 11)),
                          Text(money(total), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                        ]),
                      ]),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(children: [
                        for (final e in byCat.entries.take(6))
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(children: [
                              Container(width: 10, height: 10, decoration: BoxDecoration(color: colorOf(e.key), borderRadius: BorderRadius.circular(3))),
                              const SizedBox(width: 8),
                              Expanded(child: Text(t('cat_${e.key}'), style: const TextStyle(fontSize: 13), overflow: TextOverflow.ellipsis)),
                              Text('${(e.value / total * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                            ]),
                          ),
                      ]),
                    ),
                  ]),
          ),
          if (total > 0) ...[
            const SizedBox(height: 12),
            QCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(children: [
                for (final e in byCat.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(children: [
                      CatIcon(e.key, size: 34),
                      const SizedBox(width: 10),
                      Expanded(child: Text(t('cat_${e.key}'), style: const TextStyle(fontWeight: FontWeight.w600))),
                      Text(money(e.value), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ]),
                  ),
              ]),
            ),
          ],
          const SizedBox(height: 12),
          QCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(t('income_vs_expense'), style: const TextStyle(fontWeight: FontWeight.w800))),
                _legend(context, context.cs.primary, t('income')),
                const SizedBox(width: 10),
                _legend(context, kAmber, t('expense')),
              ]),
              const SizedBox(height: 18),
              SizedBox(
                height: 170,
                child: BarChart(BarChartData(
                  maxY: maxBar * 1.1,
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipItem: (g, gi, rod, ri) => BarTooltipItem(money(rod.toY), const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                    ),
                  ),
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 26,
                        getTitlesWidget: (v, meta) => Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(bars[v.toInt()].$1,
                              style: TextStyle(
                                fontSize: 11,
                                color: v.toInt() == 5 ? null : context.q.muted,
                                fontWeight: v.toInt() == 5 ? FontWeight.w800 : FontWeight.w500,
                              )),
                        ),
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < bars.length; i++)
                      BarChartGroupData(x: i, barsSpace: 4, barRods: [
                        BarChartRodData(toY: bars[i].$2, color: context.cs.primary, width: 9, borderRadius: BorderRadius.circular(3)),
                        BarChartRodData(toY: bars[i].$3, color: kAmber, width: 9, borderRadius: BorderRadius.circular(3)),
                      ]),
                  ],
                )),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          QCard(
            color: context.q.hero,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.auto_awesome, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Text(t('ai_conclusion'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 8),
              Text(s.stats.conclusion(s.lang), style: const TextStyle(color: Colors.white, height: 1.4, fontSize: 13.5)),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _legend(BuildContext context, Color c, String label) => Row(children: [
        Container(width: 9, height: 9, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 11.5, color: context.q.muted)),
      ]);
}
