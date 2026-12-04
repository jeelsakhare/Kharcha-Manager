import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'db.dart';
import 'export_service.dart';
import 'import_service.dart';

class ToolsTab extends StatefulWidget {
  const ToolsTab({super.key});
  @override
  State<ToolsTab> createState() => _ToolsTabState();
}

class _ToolsTabState extends State<ToolsTab> {
  bool _busy = false;

  void _snack(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> _exportDialog() async {
    int y = DateTime.now().year, m = DateTime.now().month;
    final res = await showDialog<String>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Month chuno'),
          content: Row(children: [
            Expanded(
              child: DropdownButton<int>(
                isExpanded: true,
                value: m,
                items: [for (var i = 1; i <= 12; i++) DropdownMenuItem(value: i, child: Text(monthNames[i - 1]))],
                onChanged: (v) => set(() => m = v!),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 90,
              child: DropdownButton<int>(
                isExpanded: true,
                value: y,
                items: [for (var i = 2020; i <= DateTime.now().year + 1; i++) DropdownMenuItem(value: i, child: Text('$i'))],
                onChanged: (v) => set(() => y = v!),
              ),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(c, 'xlsx'), child: const Text('Excel')),
            FilledButton(onPressed: () => Navigator.pop(c, 'pdf'), child: const Text('PDF')),
          ],
        ),
      ),
    );
    if (res == null || !mounted) return;
    await ExportService.exportMonth(context, y, m, pdf: res == 'pdf');
  }

  Future<void> _import() async {
    setState(() => _busy = true);
    try {
      final known = await AppDb.I.categories();
      final rows = await ImportService.pickAndParse(known);
      if (rows == null || !mounted) return;
      if (rows.isEmpty) {
        await showDialog(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Koi entry nahi mili'),
            content: const Text(
                'File me date + amount wali lines nahi mili. Har line me date (04-12-2026) aur amount hona chahiye. '
                'Is app se download ki hui PDF/Excel sabse accurate import hoti hai.'),
            actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
          ),
        );
        return;
      }
      final total = rows.fold(0.0, (s, e) => s + e.amount);
      final dates = rows.map((e) => e.date).toList()..sort();
      final df = DateFormat('dd MMM yyyy');
      final newCats = rows.map((e) => e.category).toSet().difference(known.toSet());
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('${rows.length} entries mili'),
          content: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Total: ${money(total)}'),
              Text('Date range: ${df.format(dates.first)} → ${df.format(dates.last)}'),
              if (newCats.isNotEmpty) Text('Naye categories: ${newCats.join(', ')}'),
              const Divider(),
              const Text('Pehli 5 entries:', style: TextStyle(fontWeight: FontWeight.bold)),
              for (final e in rows.take(5))
                Text('${DateFormat('dd-MM-yy').format(e.date)} • ${e.category} • ${money(e.amount)}${e.note.isEmpty ? '' : ' • ${e.note}'}'),
              const SizedBox(height: 8),
              const Text('Jo entries pehle se app me hain wo dobara add nahi hongi.', style: TextStyle(fontSize: 12)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Add karo')),
          ],
        ),
      );
      if (ok != true) return;
      final r = await AppDb.I.importMany(rows);
      notifyDataChanged();
      _snack('${r.added} entries add hui, ${r.skipped} pehle se thi (skip)');
    } catch (e) {
      _snack('Import me problem: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(8),
        children: [
          if (_busy) const LinearProgressIndicator(),
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('More', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          ),
          ListTile(
            leading: const Icon(Icons.upload_file),
            title: const Text('Purana data import karo'),
            subtitle: const Text('PDF / Excel / CSV se kharche apne aap add ho jayenge'),
            onTap: _busy ? null : _import,
          ),
          ListTile(
            leading: const Icon(Icons.picture_as_pdf),
            title: const Text('Month-wise PDF / Excel download'),
            subtitle: const Text('Date-wise + category-wise report'),
            onTap: _exportDialog,
          ),
          ListTile(
            leading: const Icon(Icons.backup),
            title: const Text('Poora data backup (Excel)'),
            subtitle: const Text('Saare mahino ka data ek file me'),
            onTap: () => ExportService.exportAll(context, pdf: false),
          ),
          ListTile(
            leading: const Icon(Icons.category),
            title: const Text('Categories manage karo'),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CategoriesScreen())),
          ),
        ],
      ),
    );
  }
}

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});
  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  List<String> _cats = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final c = await AppDb.I.categories();
    if (mounted) setState(() => _cats = c);
  }

  Future<void> _add() async {
    final c = TextEditingController();
    final n = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Naya category'),
        content: TextField(controller: c, autofocus: true, textCapitalization: TextCapitalization.words),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Add')),
        ],
      ),
    );
    if (n != null && n.trim().isNotEmpty) {
      await AppDb.I.addCategory(n.trim());
      _load();
    }
  }

  Future<void> _remove(String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('"$name" hatana hai?'),
        content: const Text('Purane kharche delete nahi honge, sirf dropdown list se ye category hatega.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Nahi')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Haan')),
        ],
      ),
    );
    if (ok == true) {
      await AppDb.I.deleteCategory(name);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Categories')),
      floatingActionButton: FloatingActionButton(onPressed: _add, child: const Icon(Icons.add)),
      body: ListView(
        children: [
          for (final c in _cats)
            ListTile(
              leading: Text(catEmoji(c), style: const TextStyle(fontSize: 22)),
              title: Text(c),
              trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _remove(c)),
            ),
        ],
      ),
    );
  }
}
