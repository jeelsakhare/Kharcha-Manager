import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'analytics.dart';
import 'db.dart';
import 'l10n.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _name = TextEditingController();
  final _mob = TextEditingController();
  bool _agree = false;

  void _snack(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> _skip() async {
    await AppDb.I.setSetting('asked', 'yes');
    if (mounted) Navigator.pop(context);
  }

  Future<void> _go() async {
    final n = _name.text.trim();
    final m = _mob.text.trim();
    if (n.length < 2) return _snack(t('err_name'));
    if (m.length < 10) return _snack(t('err_mobile'));
    await AppDb.I.setSetting('asked', 'yes');
    await Analytics.register(n, m);
    Analytics.sync(); // peeche chalta rahega, user ko rukna nahi padta
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => LangBuilder(builder: _build);

  Widget _build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Wrap(spacing: 8, children: [
                for (final e in langNames.entries)
                  ChoiceChip(
                    label: Text(e.value),
                    selected: e.key == appLang.value,
                    onSelected: (_) async {
                      await AppDb.I.setSetting('lang', e.key);
                      appLang.value = e.key;
                    },
                  ),
              ]),
              const SizedBox(height: 20),
              Text(t('reg_title'), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(t('reg_intro')),
              const SizedBox(height: 20),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                    labelText: t('reg_name'), border: const OutlineInputBorder(), prefixIcon: const Icon(Icons.person)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _mob,
                keyboardType: TextInputType.phone,
                maxLength: 15,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                    labelText: t('reg_mobile'), border: const OutlineInputBorder(), prefixIcon: const Icon(Icons.phone)),
              ),
              Card(
                color: cs.surfaceContainerHighest,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t('reg_collect'), style: const TextStyle(fontSize: 13)),
                    const SizedBox(height: 8),
                    Text(t('reg_not'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
              CheckboxListTile(
                value: _agree,
                onChanged: (v) => setState(() => _agree = v ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                title: Text(t('reg_consent'), style: const TextStyle(fontSize: 14)),
              ),
              const SizedBox(height: 8),
              FilledButton(
                  onPressed: _agree ? _go : null,
                  child: Padding(padding: const EdgeInsets.all(12), child: Text(t('reg_btn')))),
              TextButton(onPressed: _skip, child: Text(t('reg_skip'))),
            ],
          ),
        ),
      ),
    );
  }
}
