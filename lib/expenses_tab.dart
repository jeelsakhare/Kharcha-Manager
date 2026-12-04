import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'add_expense.dart';
import 'db.dart';
import 'export_service.dart';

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
        helpText: 'Us month ki koi bhi date chuno');
    if (d != null) setState(() => _month = DateTime(d.year, d.month));
  }

  Future<void> _confirmDelete(Expense e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete karna hai?'),
        content: Text('${e.category} • ${money(e.amount)}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Nahi')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) {
      await AppDb.I.delete(e.id!);
      notifyDataChanged();
    }
  }

  @override
  Widget build(BuildContext context) {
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
                    child: Text('${monthNames[_month.month - 1]} ${_month.year}',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  ),
                ),
                IconButton(onPressed: () => _shift(1), icon: const Icon(Icons.chevron_right)),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.download),
                  tooltip: 'Is month ka data download',
                  onSelected: (v) => ExportService.exportMonth(context, _month.year, _month.month, pdf: v == 'pdf'),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'pdf', child: Text('PDF download')),
                    PopupMenuItem(value: 'xlsx', child: Text('Excel sheet download')),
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
                    return const Center(
                        child: Text('Is month me abhi koi kharcha nahi.\nNeeche "Kharcha add karo" dabao 👇',
                            textAlign: TextAlign.center));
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
                                const Text('Is month ka total'),
                                Text(money(total), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                              ]),
                              Text('${list.length} entries'),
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
                              Text(DateFormat('EEE, dd MMM').format(DateTime.parse(entry.key)),
                                  style: TextStyle(fontWeight: FontWeight.w600, color: cs.primary)),
                              Text(money(entry.value.fold(0.0, (s, e) => s + e.amount)),
                                  style: TextStyle(color: cs.primary)),
                            ],
                          ),
                        ),
                        for (final e in entry.value)
                          ListTile(
                            leading: CircleAvatar(child: Text(catEmoji(e.category))),
                            title: Text(e.category),
                            subtitle: e.note.isEmpty ? null : Text(e.note),
                            trailing: Text(money(e.amount), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            onTap: () => Navigator.push(
                                context, MaterialPageRoute(builder: (_) => AddExpenseScreen(expense: e))),
                            onLongPress: () => _confirmDelete(e),
                          ),
                      ],
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('Tip: edit ke liye tap karo, delete ke liye long-press.',
                            textAlign: TextAlign.center, style: TextStyle(fontSize: 12)),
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
