import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'db.dart';

class _Data {
  final Map<int, double> years, months;
  final Map<String, double> cats;
  _Data(this.years, this.months, this.cats);
}

const _palette = [
  Color(0xFF009688), Color(0xFFFF7043), Color(0xFF5C6BC0), Color(0xFFFFB300),
  Color(0xFFEC407A), Color(0xFF26A69A), Color(0xFF8D6E63), Color(0xFF42A5F5),
  Color(0xFF9CCC65), Color(0xFFAB47BC), Color(0xFF78909C), Color(0xFFD4E157),
];

class DashboardTab extends StatefulWidget {
  const DashboardTab({super.key});
  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab> {
  int _year = DateTime.now().year;
  int _month = DateTime.now().month; // 0 = poora saal

  Future<_Data> _load() async {
    final yt = await AppDb.I.yearTotals();
    final mt = await AppDb.I.monthTotals(_year);
    final ct = await AppDb.I.categoryTotals(_year, _month);
    return _Data(yt, mt, ct);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ValueListenableBuilder<int>(
        valueListenable: dataVersion,
        builder: (_, __, ___) => FutureBuilder<_Data>(
          future: _load(),
          builder: (ctx, snap) {
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final d = snap.data!;
            final years = {...d.years.keys, DateTime.now().year, _year}.toList()..sort((a, b) => b.compareTo(a));
            final total = d.cats.values.fold(0.0, (a, b) => a + b);
            final cs = Theme.of(ctx).colorScheme;

            String? avg;
            if (_month != 0) {
              final now = DateTime.now();
              final dim = DateTime(_year, _month + 1, 0).day;
              final days = (now.year == _year && now.month == _month) ? now.day : dim;
              avg = money(total / days);
            }

            return ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Row(children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: _month,
                      decoration: const InputDecoration(labelText: 'Month', border: OutlineInputBorder()),
                      items: [
                        const DropdownMenuItem(value: 0, child: Text('Poora saal')),
                        for (var i = 1; i <= 12; i++) DropdownMenuItem(value: i, child: Text(monthNames[i - 1])),
                      ],
                      onChanged: (v) => setState(() => _month = v!),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 120,
                    child: DropdownButtonFormField<int>(
                      value: _year,
                      decoration: const InputDecoration(labelText: 'Year', border: OutlineInputBorder()),
                      items: [for (final y in years) DropdownMenuItem(value: y, child: Text('$y'))],
                      onChanged: (v) => setState(() => _year = v!),
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                Card(
                  color: cs.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_month == 0 ? '$_year ka total kharch' : '${monthNames[_month - 1]} $_year ka total kharch'),
                      Text(money(total), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
                      if (avg != null) Text('Daily average: $avg'),
                    ]),
                  ),
                ),
                _section(ctx, 'Month on month graph ($_year)', _bars(ctx, d.months)),
                _section(
                  ctx,
                  _month == 0 ? 'Category-wise ($_year)' : 'Category-wise (${monthNames[_month - 1]} $_year)',
                  d.cats.isEmpty ? const Padding(padding: EdgeInsets.all(16), child: Text('Is period me koi data nahi.')) : _pie(ctx, d.cats, total),
                ),
                _section(
                  ctx,
                  'Year-wise kharch',
                  Column(children: [
                    for (final y in d.years.keys.toList().reversed)
                      ListTile(
                        dense: true,
                        title: Text('$y'),
                        trailing: Text(money(d.years[y]!), style: const TextStyle(fontWeight: FontWeight.bold)),
                        onTap: () => setState(() => _year = y),
                      ),
                    if (d.years.isNotEmpty) ...[
                      const Divider(),
                      ListTile(
                        dense: true,
                        title: const Text('Ab tak kul'),
                        trailing: Text(money(d.years.values.fold(0.0, (a, b) => a + b)),
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ] else
                      const Padding(padding: EdgeInsets.all(16), child: Text('Abhi koi data nahi.')),
                  ]),
                ),
                const SizedBox(height: 80),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _section(BuildContext c, String title, Widget child) => Card(
        margin: const EdgeInsets.only(top: 12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            child,
          ]),
        ),
      );

  Widget _bars(BuildContext c, Map<int, double> m) {
    final maxV = m.values.fold(0.0, (a, b) => a > b ? a : b);
    final cs = Theme.of(c).colorScheme;
    const hidden = AxisTitles(sideTitles: SideTitles(showTitles: false));
    return SizedBox(
      height: 220,
      child: BarChart(BarChartData(
        maxY: maxV == 0 ? 100 : maxV * 1.25,
        alignment: BarChartAlignment.spaceAround,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          leftTitles: hidden,
          rightTitles: hidden,
          topTitles: hidden,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              getTitlesWidget: (v, meta) => SideTitleWidget(
                axisSide: meta.axisSide,
                child: Text(monthNames[v.toInt()].substring(0, 3), style: const TextStyle(fontSize: 10)),
              ),
            ),
          ),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (g, gi, r, ri) => BarTooltipItem(
                '${monthNames[g.x]}\n${money(r.toY)}', const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ),
        barGroups: [
          for (var i = 0; i < 12; i++)
            BarChartGroupData(x: i, barRods: [
              BarChartRodData(
                toY: m[i + 1] ?? 0,
                width: 14,
                color: (i + 1) == _month ? cs.primary : cs.primary.withOpacity(.45),
                borderRadius: BorderRadius.circular(4),
              ),
            ]),
        ],
      )),
    );
  }

  Widget _pie(BuildContext c, Map<String, double> cats, double total) {
    final entries = cats.entries.toList();
    return Column(children: [
      SizedBox(
        height: 200,
        child: PieChart(PieChartData(
          sectionsSpace: 2,
          centerSpaceRadius: 36,
          sections: [
            for (var i = 0; i < entries.length; i++)
              PieChartSectionData(
                value: entries[i].value,
                color: _palette[i % _palette.length],
                radius: 56,
                title: (entries[i].value / total * 100) >= 6 ? '${(entries[i].value / total * 100).round()}%' : '',
                titleStyle: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold),
              ),
          ],
        )),
      ),
      const SizedBox(height: 8),
      for (var i = 0; i < entries.length; i++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            Row(children: [
              Container(width: 12, height: 12, decoration: BoxDecoration(color: _palette[i % _palette.length], shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Expanded(child: Text('${catEmoji(entries[i].key)} ${entries[i].key}')),
              Text('${(entries[i].value / total * 100).toStringAsFixed(1)}%  '),
              Text(money(entries[i].value), style: const TextStyle(fontWeight: FontWeight.bold)),
            ]),
            const SizedBox(height: 4),
            LinearProgressIndicator(
              value: entries[i].value / total,
              color: _palette[i % _palette.length],
              minHeight: 4,
              borderRadius: BorderRadius.circular(2),
            ),
          ]),
        ),
    ]);
  }
}
