import 'dart:io';
import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'analytics.dart';
import 'db.dart';
import 'l10n.dart';

class ExportService {
  static Future<void> exportMonth(BuildContext ctx, int y, int m, {required bool pdf}) async {
    final list = await AppDb.I.expensesForMonth(y, m);
    if (!ctx.mounted) return;
    if (list.isEmpty) {
      ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(t('no_exp_month'))));
      return;
    }
    await _run(ctx, '${monthNames[m - 1]} $y', 'Kharcha_$y-${m.toString().padLeft(2, '0')}', list, pdf);
  }

  static Future<void> exportAll(BuildContext ctx, {required bool pdf}) async {
    final list = await AppDb.I.allExpenses();
    if (!ctx.mounted) return;
    if (list.isEmpty) {
      ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(t('no_data_all'))));
      return;
    }
    await _run(ctx, 'All Data', 'Kharcha_All_Data', list, pdf);
  }

  static Future<void> _run(BuildContext ctx, String title, String name, List<Expense> list, bool pdf) async {
    final sorted = [...list]..sort((a, b) {
        final c = a.date.compareTo(b.date);
        return c != 0 ? c : (a.id ?? 0).compareTo(b.id ?? 0);
      });
    Analytics.event(pdf ? 'export_pdf' : 'export_xlsx');
    if (pdf) {
      await _deliver(ctx, '$name.pdf', await _pdfBytes(title, sorted), 'application/pdf');
    } else {
      await _deliver(ctx, '$name.xlsx', _excelBytes(sorted),
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
    }
  }

  static Map<String, double> _byCat(List<Expense> l) {
    final m = <String, double>{};
    for (final e in l) {
      m[e.category] = (m[e.category] ?? 0) + e.amount;
    }
    return Map.fromEntries(m.entries.toList()..sort((a, b) => b.value.compareTo(a.value)));
  }

  static Future<Uint8List> _pdfBytes(String title, List<Expense> l) async {
    final total = l.fold(0.0, (s, e) => s + e.amount);
    final cats = _byCat(l);
    final df = DateFormat('dd-MM-yyyy');
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      build: (c) => [
        pw.Text('Kharcha Report - $title', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        pw.Text('Total: Rs. ${total.toStringAsFixed(2)}   |   Entries: ${l.length}'),
        pw.SizedBox(height: 14),
        pw.Text('Category-wise', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        pw.TableHelper.fromTextArray(
          headers: ['Category', 'Amount (Rs.)', 'Share'],
          data: [for (final e in cats.entries) [e.key, e.value.toStringAsFixed(2), '${(e.value / total * 100).toStringAsFixed(1)}%']],
          headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
          headerDecoration: const pw.BoxDecoration(color: PdfColors.teal100),
          cellStyle: const pw.TextStyle(fontSize: 10),
          cellAlignments: {1: pw.Alignment.centerRight, 2: pw.Alignment.centerRight},
        ),
        pw.SizedBox(height: 16),
        pw.Text('Date-wise details', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        pw.TableHelper.fromTextArray(
          headers: ['Date', 'Category', 'Note', 'Amount (Rs.)'],
          data: [
            for (final e in l)
              [df.format(e.date), e.category, e.note.length > 40 ? e.note.substring(0, 40) : e.note, e.amount.toStringAsFixed(2)]
          ],
          headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
          headerDecoration: const pw.BoxDecoration(color: PdfColors.teal100),
          cellStyle: const pw.TextStyle(fontSize: 10),
          columnWidths: {
            0: const pw.FixedColumnWidth(70),
            1: const pw.FixedColumnWidth(85),
            2: const pw.FlexColumnWidth(),
            3: const pw.FixedColumnWidth(75),
          },
          cellAlignments: {3: pw.Alignment.centerRight},
        ),
      ],
    ));
    return doc.save();
  }

  static Uint8List _excelBytes(List<Expense> l) {
    final ex = Excel.createExcel();
    ex.rename('Sheet1', 'Expenses');
    final sh = ex['Expenses'];
    final df = DateFormat('dd-MM-yyyy');
    sh.appendRow([TextCellValue('Date'), TextCellValue('Category'), TextCellValue('Note'), TextCellValue('Amount')]);
    for (final e in l) {
      sh.appendRow([TextCellValue(df.format(e.date)), TextCellValue(e.category), TextCellValue(e.note), DoubleCellValue(e.amount)]);
    }
    sh.appendRow([TextCellValue(''), TextCellValue(''), TextCellValue('TOTAL'), DoubleCellValue(l.fold(0.0, (s, e) => s + e.amount))]);
    final cs = ex['Category Summary'];
    cs.appendRow([TextCellValue('Category'), TextCellValue('Amount')]);
    for (final e in _byCat(l).entries) {
      cs.appendRow([TextCellValue(e.key), DoubleCellValue(e.value)]);
    }
    return Uint8List.fromList(ex.encode()!);
  }

  static Future<void> _deliver(BuildContext ctx, String name, Uint8List bytes, String mime) async {
    await showModalBottomSheet(
      context: ctx,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text(t('file_ready'))),
          ListTile(
            leading: const Icon(Icons.download),
            title: Text(t('save_phone')),
            onTap: () async {
              Navigator.pop(c);
              final p = await FilePicker.platform.saveFile(dialogTitle: 'Save', fileName: name, bytes: bytes);
              if (p != null && ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(t('saved'))));
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.share),
            title: Text(t('share_opt')),
            onTap: () async {
              Navigator.pop(c);
              final dir = await getTemporaryDirectory();
              final f = File('${dir.path}/$name');
              await f.writeAsBytes(bytes);
              await Share.shareXFiles([XFile(f.path, mimeType: mime)]);
            },
          ),
        ]),
      ),
    );
  }
}
