import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'analytics.dart';
import 'db.dart';
import 'export_service.dart';
import 'import_service.dart';
import 'l10n.dart';
import 'register_screen.dart';

class ToolsTab extends StatefulWidget {
  const ToolsTab({super.key});
  @override
  State<ToolsTab> createState() => _ToolsTabState();
}

class _ToolsTabState extends State<ToolsTab> {
  bool _busy = false;
  bool _share = false;

  @override
  void initState() {
    super.initState();
    _loadShare();
  }

  Future<void> _loadShare() async {
    final v = await Analytics.consented();
    if (mounted) setState(() => _share = v);
  }

  Future<void> _privacy() async {
    if (_share) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(t('privacy_stop_q')),
          content: Text(t('privacy_stop_body')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('no'))),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(t('yes'))),
          ],
        ),
      );
      if (ok == true) await Analytics.stop();
    } else {
      await Navigator.push(context, MaterialPageRoute(fullscreenDialog: true, builder: (_) => const RegisterScreen()));
    }
    _loadShare();
  }

  void _snack(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> _pickLang() async {
    final code = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text(t('choose_lang')),
        children: [
          for (final e in langNames.entries)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, e.key),
              child: Row(children: [
                Expanded(child: Text(e.value, style: const TextStyle(fontSize: 18))),
                if (e.key == appLang.value) const Icon(Icons.check),
              ]),
            ),
        ],
      ),
    );
    if (code != null && code != appLang.value) {
      await AppDb.I.setSetting('lang', code);
      appLang.value = code; // poori app nayi language me ban jayegi
    }
  }

  Future<void> _exportDialog() async {
    int y = DateTime.now().year, m = DateTime.now().month;
    final res = await showDialog<String>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(t('choose_month')),
          content: Row(children: [
            Expanded(
              child: DropdownButton<int>(
                isExpanded: true,
                value: m,
                items: [for (var i = 1; i <= 12; i++) DropdownMenuItem(value: i, child: Text(mName(i)))],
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
            TextButton(onPressed: () => Navigator.pop(c), child: Text(t('cancel'))),
            TextButton(onPressed: () => Navigator.pop(c, 'xlsx'), child: Text(t('excel'))),
            FilledButton(onPressed: () => Navigator.pop(c, 'pdf'), child: Text(t('pdf'))),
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
            title: Text(t('no_entries')),
            content: Text(t('no_entries_body')),
            actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(t('ok')))],
          ),
        );
        return;
      }
      final total = rows.fold(0.0, (s, e) => s + e.amount);
      final dates = rows.map((e) => e.date).toList()..sort();
      final newCats = rows.map((e) => e.category).toSet().difference(known.toSet());
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(t('found_n', {'n': '${rows.length}'})),
          content: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t('total_v', {'v': money(total)})),
              Text(t('date_range', {'a': fmtDate(dates.first), 'b': fmtDate(dates.last)})),
              if (newCats.isNotEmpty) Text(t('new_cats', {'c': newCats.join(', ')})),
              const Divider(),
              Text(t('first5'), style: const TextStyle(fontWeight: FontWeight.bold)),
              for (final e in rows.take(5))
                Text('${DateFormat('dd-MM-yy').format(e.date)} • ${catLabel(e.category)} • ${money(e.amount)}${e.note.isEmpty ? '' : ' • ${e.note}'}'),
              const SizedBox(height: 8),
              Text(t('dup_note'), style: const TextStyle(fontSize: 12)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('cancel'))),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(t('add_them'))),
          ],
        ),
      );
      if (ok != true) return;
      final r = await AppDb.I.importMany(rows);
      notifyDataChanged();
      Analytics.event('import');
      _snack(t('import_done', {'a': '${r.added}', 's': '${r.skipped}'}));
    } catch (e) {
      _snack(t('import_err', {'e': '$e'}));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => LangBuilder(builder: _build);

  Widget _build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(8),
              children: [
                if (_busy) const LinearProgressIndicator(),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(t('settings_title'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                ),
                ListTile(
                  leading: const Icon(Icons.language),
                  title: Text(t('set_lang')),
                  subtitle: Text(langNames[appLang.value] ?? 'English'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _pickLang,
                ),
                if (kBackendUrl.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.shield_outlined),
                    title: Text(t('set_privacy')),
                    subtitle: Text(_share ? t('privacy_on') : t('privacy_off')),
                    onTap: _privacy,
                  ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.upload_file),
                  title: Text(t('set_import')),
                  subtitle: Text(t('set_import_sub')),
                  onTap: _busy ? null : _import,
                ),
                ListTile(
                  leading: const Icon(Icons.picture_as_pdf),
                  title: Text(t('set_export')),
                  subtitle: Text(t('set_export_sub')),
                  onTap: _exportDialog,
                ),
                ListTile(
                  leading: const Icon(Icons.backup),
                  title: Text(t('set_backup')),
                  subtitle: Text(t('set_backup_sub')),
                  onTap: () => ExportService.exportAll(context, pdf: false),
                ),
                ListTile(
                  leading: const Icon(Icons.category),
                  title: Text(t('set_cats')),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CategoriesScreen())),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Text('App developed by Jeel Sakhare',
                style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant, fontWeight: FontWeight.w500)),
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
        title: Text(t('new_cat')),
        content: TextField(controller: c, autofocus: true, textCapitalization: TextCapitalization.words),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: Text(t('add'))),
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
        title: Text(t('rm_cat_q', {'n': catLabel(name)})),
        content: Text(t('rm_cat_body')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('no'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('yes'))),
        ],
      ),
    );
    if (ok == true) {
      await AppDb.I.deleteCategory(name);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) => LangBuilder(builder: _build);

  Widget _build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('categories'))),
      floatingActionButton: FloatingActionButton(onPressed: _add, child: const Icon(Icons.add)),
      body: ListView(
        children: [
          for (final c in _cats)
            ListTile(
              leading: Text(catEmoji(c), style: const TextStyle(fontSize: 22)),
              title: Text(catLabel(c)),
              trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _remove(c)),
            ),
        ],
      ),
    );
  }
}
