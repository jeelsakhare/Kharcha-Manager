import 'package:flutter/material.dart';
import 'add_expense.dart';
import 'db.dart';
import 'export_service.dart';
import 'l10n.dart';

class ExpensesTab extends StatefulWidget {
  const ExpensesTab({super.key});
  @override
  State<ExpensesTab> createState() => _ExpensesTabState();
}

class _ExpensesTabState extends State<ExpensesTab> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  void _shift(int d) => setState(() => _month = DateTime(_month.year, _month.month + d));

  Future<void> _pick() async {
    final d = await showDatePicker(
        context: context,
        initialDate: _month,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
        helpText: t('pick_month_help'));
    if (d != null) setState(() => _month = DateTime(d.year, d.month));
  }

  Future<void> _confirmDelete(Expense e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('del_q')),
        content: Text('${catLabel(e.category)} • ${money(e.amount)}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('no'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('delete'))),
        ],
      ),
    );
    if (ok == true) {
      await AppDb.I.delete(e.id!);
      notifyDataChanged();
    }
  }

  @override
  Widget build(BuildContext context) => LangBuilder(builder: _build);

  Widget _build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Row(
              children: [
                IconButton(onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left)),
                Expanded(
                  child: TextButton(
                    onPressed: _pick,
                    child: Text('${mName(_month.month)} ${_month.year}',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  ),
                ),
                IconButton(onPressed: () => _shift(1), icon: const Icon(Icons.chevron_right)),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.download),
                  tooltip: t('dl_tooltip'),
                  onSelected: (v) => ExportService.exportMonth(context, _month.year, _month.month, pdf: v == 'pdf'),
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'pdf', child: Text(t('dl_pdf'))),
                    PopupMenuItem(value: 'xlsx', child: Text(t('dl_xlsx'))),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: ValueListenableBuilder<int>(
              valueListenable: dataVersion,
              builder: (_, __, ___) => FutureBuilder<List<Expense>>(
                future: AppDb.I.expensesForMonth(_month.year, _month.month),
                builder: (ctx, snap) {
                  if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                  final list = snap.data!;
                  final total = list.fold(0.0, (s, e) => s + e.amount);
                  if (list.isEmpty) {
                    return Center(child: Text(t('empty_month'), textAlign: TextAlign.center));
                  }
                  final byDate = <String, List<Expense>>{};
                  for (final e in list) {
                    byDate.putIfAbsent(e.dateStr, () => []).add(e);
                  }
                  return ListView(
                    padding: const EdgeInsets.only(bottom: 90),
                    children: [
                      Card(
                        color: cs.primaryContainer,
                        margin: const EdgeInsets.all(12),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(t('month_total')),
                                Text(money(total), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                              ]),
                              Text(t('entries', {'n': '${list.length}'})),
                            ],
                          ),
                        ),
                      ),
                      for (final entry in byDate.entries) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(fmtDay(DateTime.parse(entry.key)),
                                  style: TextStyle(fontWeight: FontWeight.w600, color: cs.primary)),
                              Text(money(entry.value.fold(0.0, (s, e) => s + e.amount)),
                                  style: TextStyle(color: cs.primary)),
                            ],
                          ),
                        ),
                        for (final e in entry.value)
                          ListTile(
                            leading: CircleAvatar(child: Text(catEmoji(e.category))),
                            title: Text(catLabel(e.category)),
                            subtitle: e.note.isEmpty ? null : Text(e.note),
                            trailing: Text(money(e.amount), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            onTap: () => Navigator.push(
                                context, MaterialPageRoute(builder: (_) => AddExpenseScreen(expense: e))),
                            onLongPress: () => _confirmDelete(e),
                          ),
                      ],
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(t('tip_edit'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
