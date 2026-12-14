import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

/// Jab bhi data change ho, ye notifier screens ko refresh karta hai.
final ValueNotifier<int> dataVersion = ValueNotifier<int>(0);
void notifyDataChanged() => dataVersion.value++;

const defaultCategories = [
  'Petrol', 'Food', 'Snacks', 'Chocolate', 'Chai', 'Grocery',
  'Recharge', 'Travel', 'Shopping', 'Bills', 'Medical', 'Other',
];

const monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

final NumberFormat _nf = NumberFormat.decimalPattern('en_IN')..maximumFractionDigits = 2;
String money(double v) => '₹${_nf.format(v)}';
String isoDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

String catEmoji(String name) {
  final n = name.toLowerCase();
  const map = {
    'petrol': '⛽', 'fuel': '⛽', 'food': '🍽️', 'snack': '🍿', 'chocolate': '🍫',
    'chai': '🍵', 'tea': '🍵', 'coffee': '☕', 'grocery': '🛒', 'recharge': '📱',
    'travel': '🚌', 'shopping': '🛍️', 'bill': '💡', 'medical': '💊', 'other': '📦',
  };
  for (final e in map.entries) {
    if (n.contains(e.key)) return e.value;
  }
  return '🏷️';
}

class Expense {
  int? id;
  DateTime date;
  double amount;
  String category;
  String note;
  Expense({this.id, required this.date, required this.amount, required this.category, this.note = ''});

  String get dateStr => isoDate(date);

  Map<String, Object?> toMap() => {
        'id': id,
        'date': dateStr,
        'amount': amount,
        'category': category,
        'note': note,
      };

  factory Expense.fromMap(Map<String, Object?> m) => Expense(
        id: m['id'] as int?,
        date: DateTime.parse(m['date'] as String),
        amount: (m['amount'] as num).toDouble(),
        category: m['category'] as String,
        note: (m['note'] as String?) ?? '',
      );
}

class AppDb {
  static final AppDb I = AppDb._();
  AppDb._();
  Database? _db;
  Future<Database> get db async => _db ??= await _open();

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), 'kharcha.db');
    return openDatabase(path, version: 1, onCreate: (d, v) async {
      await d.execute(
          'CREATE TABLE expenses(id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT NOT NULL, amount REAL NOT NULL, category TEXT NOT NULL, note TEXT)');
      await d.execute('CREATE TABLE categories(name TEXT PRIMARY KEY)');
      for (final c in defaultCategories) {
        await d.insert('categories', {'name': c});
      }
    });
  }

  // ---------- settings (language etc.) ----------
  Future<String?> getSetting(String k) async {
    final d = await db;
    await d.execute('CREATE TABLE IF NOT EXISTS settings(k TEXT PRIMARY KEY, v TEXT)');
    final r = await d.query('settings', where: 'k=?', whereArgs: [k]);
    return r.isEmpty ? null : r.first['v'] as String?;
  }

  Future<void> setSetting(String k, String v) async {
    final d = await db;
    await d.execute('CREATE TABLE IF NOT EXISTS settings(k TEXT PRIMARY KEY, v TEXT)');
    await d.insert('settings', {'k': k, 'v': v}, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ---------- categories ----------
  Future<List<String>> categories() async {
    final d = await db;
    final r = await d.query('categories', orderBy: 'rowid');
    return r.map((e) => e['name'] as String).toList();
  }

  Future<void> addCategory(String name) async {
    final d = await db;
    await d.insert('categories', {'name': name}, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> deleteCategory(String name) async {
    final d = await db;
    await d.delete('categories', where: 'name=?', whereArgs: [name]);
  }

  // ---------- expenses ----------
  Future<int> expenseCount() async {
    final d = await db;
    return Sqflite.firstIntValue(await d.rawQuery('SELECT COUNT(*) FROM expenses')) ?? 0;
  }

  Future<void> insert(Expense e) async {
    final d = await db;
    await d.insert('expenses', e.toMap()..remove('id'));
  }

  Future<void> update(Expense e) async {
    final d = await db;
    await d.update('expenses', e.toMap()..remove('id'), where: 'id=?', whereArgs: [e.id]);
  }

  Future<void> delete(int id) async {
    final d = await db;
    await d.delete('expenses', where: 'id=?', whereArgs: [id]);
  }

  Future<List<Expense>> expensesForMonth(int y, int m) async {
    final d = await db;
    final r = await d.query('expenses',
        where: 'date >= ? AND date < ?',
        whereArgs: [isoDate(DateTime(y, m, 1)), isoDate(DateTime(y, m + 1, 1))],
        orderBy: 'date DESC, id DESC');
    return r.map(Expense.fromMap).toList();
  }

  Future<List<Expense>> allExpenses() async {
    final d = await db;
    final r = await d.query('expenses', orderBy: 'date ASC, id ASC');
    return r.map(Expense.fromMap).toList();
  }

  Future<Map<int, double>> yearTotals() async {
    final d = await db;
    final r = await d.rawQuery(
        'SELECT CAST(substr(date,1,4) AS INTEGER) y, SUM(amount) t FROM expenses GROUP BY y ORDER BY y');
    return {for (final e in r) e['y'] as int: (e['t'] as num).toDouble()};
  }

  Future<Map<int, double>> monthTotals(int year) async {
    final d = await db;
    final r = await d.rawQuery(
        'SELECT CAST(substr(date,6,2) AS INTEGER) m, SUM(amount) t FROM expenses WHERE substr(date,1,4)=? GROUP BY m',
        [year.toString()]);
    return {for (final e in r) e['m'] as int: (e['t'] as num).toDouble()};
  }

  /// month = 0 -> poora saal
  Future<Map<String, double>> categoryTotals(int year, int month) async {
    final d = await db;
    final start = month == 0 ? DateTime(year, 1, 1) : DateTime(year, month, 1);
    final end = month == 0 ? DateTime(year + 1, 1, 1) : DateTime(year, month + 1, 1);
    final r = await d.rawQuery(
        'SELECT category c, SUM(amount) t FROM expenses WHERE date >= ? AND date < ? GROUP BY category ORDER BY t DESC',
        [isoDate(start), isoDate(end)]);
    return {for (final e in r) e['c'] as String: (e['t'] as num).toDouble()};
  }

  /// Import: pehle se jo entries hain unko dobara add nahi karta.
  Future<({int added, int skipped})> importMany(List<Expense> list) async {
    final d = await db;
    int added = 0, skipped = 0;
    String key(Expense e) => '${e.dateStr}|${e.amount.toStringAsFixed(2)}|${e.category}|${e.note}';
    await d.transaction((t) async {
      final existing = <String, int>{};
      for (final r in await t.query('expenses')) {
        final k = key(Expense.fromMap(r));
        existing[k] = (existing[k] ?? 0) + 1;
      }
      for (final e in list) {
        final k = key(e);
        if ((existing[k] ?? 0) > 0) {
          existing[k] = existing[k]! - 1;
          skipped++;
          continue;
        }
        await t.insert('categories', {'name': e.category}, conflictAlgorithm: ConflictAlgorithm.ignore);
        await t.insert('expenses', e.toMap()..remove('id'));
        added++;
      }
    });
    return (added: added, skipped: skipped);
  }
}
