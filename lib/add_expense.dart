import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'db.dart';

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
        title: const Text('Naya category'),
        content: TextField(controller: c, autofocus: true, textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(hintText: 'e.g. Gym, Movie, Gift')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Add')),
        ],
      ),
    );
  }

  Future<void> _save({bool again = false}) async {
    final a = double.tryParse(_amt.text.replaceAll(',', '').trim());
    if (a == null || a <= 0) return _snack('Sahi amount dalo');
    if (_cat == null) return _snack('Category chuno');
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
      _snack('Add ho gaya ✅ — ab agla dalo');
    } else {
      Navigator.pop(context);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete karna hai?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Nahi')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Haan, delete')),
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
  Widget build(BuildContext context) {
    final editing = widget.expense != null;
    final amountEntered = (double.tryParse(_amt.text.replaceAll(',', '').trim()) ?? 0) > 0;
    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Kharcha edit karo' : 'Kharcha add karo'),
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
            decoration: const InputDecoration(prefixText: '₹ ', labelText: 'Amount', border: OutlineInputBorder()),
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
                    decoration: const InputDecoration(labelText: 'Kis cheez pe kharch kiya?', border: OutlineInputBorder()),
                    items: [
                      ..._cats.map((c) => DropdownMenuItem(value: c, child: Text('${catEmoji(c)}  $c'))),
                      const DropdownMenuItem(value: '__new__', child: Text('➕  Naya category add karo')),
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
                    decoration: const InputDecoration(labelText: 'Note (optional)', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final d = await showDatePicker(
                          context: context, initialDate: _date, firstDate: DateTime(2000), lastDate: DateTime(2100));
                      if (d != null) setState(() => _date = d);
                    },
                    icon: const Icon(Icons.calendar_today),
                    label: Text('Date: ${DateFormat('dd MMM yyyy').format(_date)}'),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(onPressed: _save, child: const Padding(padding: EdgeInsets.all(12), child: Text('Save'))),
                  if (!editing) ...[
                    const SizedBox(height: 8),
                    OutlinedButton(
                        onPressed: () => _save(again: true),
                        child: const Padding(padding: EdgeInsets.all(12), child: Text('Save + ek aur add karo'))),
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
