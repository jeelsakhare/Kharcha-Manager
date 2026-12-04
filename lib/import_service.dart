import 'dart:convert';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'db.dart';

class _DateHit {
  final DateTime date;
  final Match m;
  _DateHit(this.date, this.m);
}

/// PDF / Excel / CSV se purana data padh kar Expense list banata hai.
class ImportService {
  static const _months = {
    'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6,
    'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
  };
  static final _isoRe = RegExp(r'\b(\d{4})-(\d{1,2})-(\d{1,2})\b');
  static final _dmyRe = RegExp(r'\b(\d{1,2})[-/.](\d{1,2})[-/.](\d{4})\b');
  static final _textRe = RegExp(
      r'\b(\d{1,2})(?:st|nd|rd|th)?[\s-]+(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\.?,?[\s-]+(\d{4})\b',
      caseSensitive: false);
  static final _numRe = RegExp(r'\d[\d,]*(?:\.\d+)?');
  static final _skipRe = RegExp(r'\b(total|grand|page|category-wise|date-wise)\b', caseSensitive: false);
  static final _rsRe = RegExp(r'\b(?:Rs|INR)\b\.?|₹', caseSensitive: false);

  /// File chuno aur parse karo. Cancel karne par null.
  static Future<List<Expense>?> pickAndParse(List<String> known) async {
    final r = await FilePicker.platform.pickFiles(
        type: FileType.custom, allowedExtensions: ['pdf', 'xlsx', 'csv'], withData: true);
    if (r == null || r.files.isEmpty) return null;
    final f = r.files.first;
    final bytes = f.bytes;
    if (bytes == null) throw Exception('File read nahi ho payi');
    final ext = (f.extension ?? '').toLowerCase();
    List<String> lines;
    if (ext == 'pdf') {
      final doc = PdfDocument(inputBytes: bytes);
      final text = PdfTextExtractor(doc).extractText(layoutText: true);
      doc.dispose();
      lines = text.split(RegExp(r'\r?\n'));
    } else if (ext == 'xlsx') {
      lines = [];
      final ex = Excel.decodeBytes(bytes);
      for (final sheet in ex.tables.values) {
        for (final row in sheet.rows) {
          lines.add(row.map((c) => c?.value == null ? '' : c!.value.toString()).join('  '));
        }
      }
    } else {
      lines = _csvLines(utf8.decode(bytes, allowMalformed: true));
    }
    return parseLines(lines, known);
  }

  static List<String> _csvLines(String text) {
    return text.split(RegExp(r'\r?\n')).map((l) {
      final cells = <String>[];
      var buf = StringBuffer();
      var q = false;
      for (final ch in l.split('')) {
        if (ch == '"') {
          q = !q;
        } else if (ch == ',' && !q) {
          cells.add(buf.toString().trim());
          buf = StringBuffer();
        } else {
          buf.write(ch);
        }
      }
      cells.add(buf.toString().trim());
      return cells.join('  ');
    }).toList();
  }

  static _DateHit? _findDate(String s) {
    for (final re in [_isoRe, _dmyRe, _textRe]) {
      final m = re.firstMatch(s);
      if (m == null) continue;
      int y, mo, d;
      if (re == _isoRe) {
        y = int.parse(m[1]!);
        mo = int.parse(m[2]!);
        d = int.parse(m[3]!);
      } else if (re == _dmyRe) {
        d = int.parse(m[1]!);
        mo = int.parse(m[2]!);
        y = int.parse(m[3]!);
      } else {
        d = int.parse(m[1]!);
        mo = _months[m[2]!.toLowerCase()]!;
        y = int.parse(m[3]!);
      }
      if (mo < 1 || mo > 12 || d < 1 || d > 31 || y < 2000 || y > 2100) continue;
      return _DateHit(DateTime(y, mo, d), m);
    }
    return null;
  }

  static String _title(String s) =>
      s.split(' ').where((w) => w.isNotEmpty).map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase()).join(' ');

  static List<Expense> parseLines(List<String> lines, List<String> known) {
    final out = <Expense>[];
    DateTime? cur;
    final sortedKnown = [...known]..sort((a, b) => b.length.compareTo(a.length));

    for (final raw in lines) {
      var line = raw.replaceAll('\u00a0', ' ').trim();
      if (line.isEmpty || _skipRe.hasMatch(line)) continue;

      final dh = _findDate(line);
      if (dh != null) {
        cur = dh.date;
        line = line.replaceRange(dh.m.start, dh.m.end, ' ');
      }
      if (cur == null) continue;

      line = line.replaceAll(_rsRe, ' ');
      final nums = _numRe.allMatches(line).toList();
      if (nums.isEmpty) continue;
      final last = nums.last;
      final amount = double.tryParse(last.group(0)!.replaceAll(',', ''));
      if (amount == null || amount <= 0) continue;

      final rem = line.replaceRange(last.start, last.end, ' ').trim();
      final norm = rem.replaceAll(RegExp(r'\s+'), ' ').trim();
      var cat = 'Other';
      var note = '';

      if (norm.isNotEmpty) {
        final low = norm.toLowerCase();
        String? hit;
        for (final k in sortedKnown) {
          if (low.startsWith(k.toLowerCase())) {
            hit = k;
            break;
          }
        }
        if (hit != null) {
          cat = hit;
          note = norm.substring(hit.length);
        } else {
          for (final k in sortedKnown) {
            if (low.contains(k.toLowerCase())) {
              hit = k;
              break;
            }
          }
          if (hit != null) {
            cat = hit;
            note = norm;
          } else {
            final parts = rem
                .split(RegExp(r'\s{2,}|\s[-–|]\s|\||,'))
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .toList();
            if (parts.isNotEmpty && parts.first.split(' ').length <= 2) {
              cat = _title(parts.first);
              note = parts.skip(1).join(' ');
            } else {
              note = norm;
            }
          }
        }
        note = note.replaceAll(RegExp(r'^[\s\-–|:,.]+|[\s\-–|:,.]+$'), '');
      }
      out.add(Expense(date: cur, amount: amount, category: cat, note: note));
    }
    return out;
  }
}
