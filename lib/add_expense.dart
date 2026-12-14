import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'db.dart';
import 'l10n.dart';

class AddExpenseScreen extends StatefulWidget {
  final Expense? expense; // edit mode
  const AddExpenseScreen({super.key, this.expense});
  @override
  State<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends State<AddExpenseScreen> {
  final _amt = TextEditingController();
  final _note = TextEditingController();
  DateTime _date = DateTime.now();
  String? _cat;
  List<String> _cats = [];

  @override
  void initState() {
    super.initState();
    final e = widget.expense;
    if (e != null) {
      _amt.text = e.amount == e.amount.roundToDouble() ? e.amount.toInt().toString() : e.amount.toString();
      _note.text = e.note;
      _date = e.date;
      _cat = e.category;
    }
    _loadCats();
  }

  Future<void> _loadCats() async {
    final c = await AppDb.I.categories();
    if (_cat != null && !c.contains(_cat)) c.add(_cat!);
    if (mounted) setState(() => _cats = c);
  }

  void _snack(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<String?> _askName() {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('new_cat')),
        content: TextField(
            controller: c,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(hintText: t('new_cat_hint'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: Text(t('add'))),
        ],
      ),
    );
  }

  Future<void> _save({bool again = false}) async {
    final a = double.tryParse(_amt.text.replaceAll(',', '').trim());
    if (a == null || a <= 0) return _snack(t('err_amount'));
    if (_cat == null) return _snack(t('err_cat'));
    final e = Expense(id: widget.expense?.id, date: _date, amount: a, category: _cat!, note: _note.text.trim());
    if (e.id == null) {
      await AppDb.I.insert(e);
    } else {
      await AppDb.I.update(e);
    }
    notifyDataChanged();
    if (!mounted) return;
    if (again) {
      setState(() {
        _amt.clear();
        _note.clear();
        _cat = null;
      });
      _snack(t('added_next'));
    } else {
      Navigator.pop(context);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('del_q')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('no'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('del_yes'))),
        ],
      ),
    );
    if (ok == true) {
      await AppDb.I.delete(widget.expense!.id!);
      notifyDataChanged();
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => LangBuilder(builder: _build);

  Widget _build(BuildContext context) {
    final editing = widget.expense != null;
    final amountEntered = (double.tryParse(_amt.text.replaceAll(',', '').trim()) ?? 0) > 0;
    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? t('edit_title') : t('add_title')),
        actions: [if (editing) IconButton(onPressed: _delete, icon: const Icon(Icons.delete_outline))],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _amt,
            autofocus: !editing,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
            decoration: InputDecoration(prefixText: '₹ ', labelText: t('amount'), border: const OutlineInputBorder()),
            onChanged: (_) => setState(() {}),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            child: Column(
              children: [
                if (amountEntered) ...[
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    key: ValueKey(_cat),
                    value: _cat,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: t('cat_q'), border: const OutlineInputBorder()),
                    items: [
                      ..._cats.map((c) => DropdownMenuItem(value: c, child: Text('${catEmoji(c)}  ${catLabel(c)}'))),
                      DropdownMenuItem(value: '__new__', child: Text('➕  ${t('new_cat_opt')}')),
                    ],
                    onChanged: (v) async {
                      if (v == '__new__') {
                        final n = (await _askName())?.trim();
                        if (n != null && n.isNotEmpty) {
                          await AppDb.I.addCategory(n);
                          await _loadCats();
                          setState(() => _cat = n);
                        }
                      } else {
                        setState(() => _cat = v);
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _note,
                    decoration: InputDecoration(labelText: t('note_opt'), border: const OutlineInputBorder()),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final d = await showDatePicker(
                          context: context, initialDate: _date, firstDate: DateTime(2000), lastDate: DateTime(2100));
                      if (d != null) setState(() => _date = d);
                    },
                    icon: const Icon(Icons.calendar_today),
                    label: Text(t('date_lbl', {'d': fmtDate(_date)})),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(onPressed: _save, child: Padding(padding: const EdgeInsets.all(12), child: Text(t('save')))),
                  if (!editing) ...[
                    const SizedBox(height: 8),
                    OutlinedButton(
                        onPressed: () => _save(again: true),
                        child: Padding(padding: const EdgeInsets.all(12), child: Text(t('save_again')))),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
