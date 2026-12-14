import 'package:flutter/material.dart';
import 'add_expense.dart';
import 'analytics.dart';
import 'dashboard_tab.dart';
import 'db.dart';
import 'expenses_tab.dart';
import 'l10n.dart';
import 'register_screen.dart';
import 'tools_tab.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final saved = await AppDb.I.getSetting('lang');
  if (saved != null && langNames.containsKey(saved)) appLang.value = saved;
  Analytics.sync(); // sirf unka data jata hai jinhone consent diya hai
  runApp(const KharchaApp());
}

class KharchaApp extends StatelessWidget {
  const KharchaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: appLang,
      builder: (_, __, ___) => MaterialApp(
        title: t('app_name'),
        debugShowCheckedModeBanner: false,
        theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.teal, brightness: Brightness.light),
        darkTheme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.teal, brightness: Brightness.dark),
        themeMode: ThemeMode.system,
        home: const Home(),
      ),
    );
  }
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int _i = 0;

  @override
  void initState() {
    super.initState();
    // Pehli baar: register screen (sirf tab jab backend URL set ho)
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (kBackendUrl.isEmpty) return;
      final asked = await AppDb.I.getSetting('asked');
      if (asked == 'yes' || !mounted) return;
      Navigator.push(context, MaterialPageRoute(fullscreenDialog: true, builder: (_) => const RegisterScreen()));
    });
  }

  @override
  Widget build(BuildContext context) => LangBuilder(builder: _build);

  Widget _build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _i, children: const [ExpensesTab(), DashboardTab(), ToolsTab()]),
      floatingActionButton: _i == 2
          ? null
          : FloatingActionButton.extended(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddExpenseScreen())),
              icon: const Icon(Icons.add),
              label: Text(t('fab_add')),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _i,
        onDestinationSelected: (v) => setState(() => _i = v),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.receipt_long_outlined), selectedIcon: const Icon(Icons.receipt_long), label: t('tab_expenses')),
          NavigationDestination(icon: const Icon(Icons.dashboard_outlined), selectedIcon: const Icon(Icons.dashboard), label: t('tab_dashboard')),
          NavigationDestination(icon: const Icon(Icons.settings_outlined), selectedIcon: const Icon(Icons.settings), label: t('tab_settings')),
        ],
      ),
    );
  }
}
