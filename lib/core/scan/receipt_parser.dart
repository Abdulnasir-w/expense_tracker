import 'dart:math' as math;

/// One line of text found by OCR, with where it sits on the photo.
class OcrLine {
  const OcrLine(this.text,
      {required this.top, required this.bottom, required this.left});
  final String text;
  final double top;
  final double bottom;
  final double left;

  double get centerY => (top + bottom) / 2;
  double get height => bottom - top;
}

class ParsedReceipt {
  const ParsedReceipt(
      {this.amountMinor, this.date, this.merchant, this.rawText = ''});

  /// Total in minor units (amount x 100), or null if none was found.
  final int? amountMinor;
  final DateTime? date;
  final String? merchant;
  final String rawText;

  bool get foundAnything =>
      amountMinor != null || date != null || merchant != null;
}

/// Turns OCR text into a total, a date and a merchant. Plain rules, no AI:
/// predictable, instant, and unit-testable.
///
/// Handles "1,234.50", "1.234,50", "1 234,50" and whole-number totals such as
/// "TOTAL 1,250", English/German/French/Spanish/Italian total keywords and
/// month names, and decides day-first vs month-first dates from the country.
class ReceiptParser {
  ReceiptParser({this.countryCode, DateTime? now})
      : now = now ?? DateTime.now();

  final String? countryCode;
  final DateTime now;

  ParsedReceipt parse(List<OcrLine> lines) {
    final rows = _rows(lines);
    return ParsedReceipt(
      amountMinor: _findTotal(rows),
      date: _findDate(rows.join('\n')),
      merchant: _findMerchant(rows),
      rawText: rows.join('\n'),
    );
  }

  // ───────────────────────── rows ─────────────────────────

  /// OCR often splits "TOTAL" and "12.99" into two lines on the same row.
  /// Group lines whose vertical centres match, then read them left to right.
  List<String> _rows(List<OcrLine> lines) {
    final sorted = [...lines]..sort((a, b) => a.centerY.compareTo(b.centerY));
    final groups = <List<OcrLine>>[];
    for (final l in sorted) {
      if (groups.isNotEmpty) {
        final g = groups.last;
        final cy = g.map((e) => e.centerY).reduce((a, b) => a + b) / g.length;
        final h = g.map((e) => e.height).reduce(math.max);
        if ((l.centerY - cy).abs() <= math.max(h, l.height) * 0.6) {
          g.add(l);
          continue;
        }
      }
      groups.add([l]);
    }
    return [
      for (final g in groups)
        (g..sort((a, b) => a.left.compareTo(b.left)))
            .map((e) => e.text.trim())
            .where((t) => t.isNotEmpty)
            .join(' '),
    ].where((r) => r.trim().isNotEmpty).toList();
  }

  // ───────────────────────── amount ─────────────────────────

  static final _money = RegExp(
      r'(?<![\d.,])(\d{1,3}(?:[ ,.]\d{3})+(?:[.,]\d{1,2})?|\d+(?:[.,]\d{1,2})?)(?!\d)');

  static final _strong = RegExp(
      r'grand\s*total|total\s*due|amount\s*due|balance\s*due|total\s*to\s*pay|net\s*total|total\s*amount|amount\s*payable|gesamtbetrag|zu\s*zahlen|\u00e0\s*payer|a\s*pagar|da\s*pagare|totale\s*complessivo|importe\s*total',
      caseSensitive: false);
  static final _weak = RegExp(
      r'\btotal\b|\btotale\b|\btotaal\b|\bgesamt\b|\bsumme\b|\bbetrag\b|\bimporte\b|\btoplam\b|\bjumlah\b|\brazem\b',
      caseSensitive: false);
  static final _notTotal = RegExp(
      r'sub\s*-?\s*total|zwischensumme|tax|vat|gst|mwst|iva|change|tender|cash|discount|rabatt|before|tip|rounding|savings|points',
      caseSensitive: false);
  static final _skipFallback = RegExp(
      r'cash|change|tender|card|visa|master|phone|tel|fax|invoice|ref|order|qty|receipt\s*no|ntn|gst\s*no|account|a/c|iban|auth|terminal|\bid\b',
      caseSensitive: false);

  List<int> _amountsIn(String row) {
    final out = <int>[];
    for (final m in _money.allMatches(row)) {
      final end = m.end;
      if (end < row.length && row[end] == '%') continue; // 15% is not money
      final v = _toMinor(m.group(1)!);
      if (v != null) out.add(v);
    }
    return out;
  }

  int? _findTotal(List<String> rows) {
    int? best;
    var bestPriority = 0;
    for (final row in rows) {
      final lower = row.toLowerCase();
      var priority = 0;
      if (_strong.hasMatch(lower)) {
        priority = 3;
      } else if (_weak.hasMatch(lower) && !_notTotal.hasMatch(lower)) {
        priority = 2;
      }
      if (priority == 0) continue;
      final amounts = _amountsIn(row);
      if (amounts.isEmpty) continue;
      final value = amounts.last; // the rightmost number is the amount
      if (priority > bestPriority ||
          (priority == bestPriority && value > (best ?? 0))) {
        best = value;
        bestPriority = priority;
      }
    }
    if (best != null) return best;

    // No "total" row: take the largest plausible amount on the receipt.
    var max = 0;
    for (final row in rows) {
      if (_skipFallback.hasMatch(row) || _dateAny.hasMatch(row)) continue;
      for (final a in _amountsIn(row)) {
        if (a > max && a < 100000000 * 100) max = a;
      }
    }
    return max > 0 ? max : null;
  }

  /// "1,234.50" "1.234,50" "1 234,50" "12,50" "1,250" -> minor units.
  int? _toMinor(String raw) {
    final s = raw.replaceAll(RegExp(r'\s'), '');
    final lastDot = s.lastIndexOf('.');
    final lastComma = s.lastIndexOf(',');
    final sepIdx = math.max(lastDot, lastComma);

    String intPart;
    var frac = '';
    if (sepIdx == -1) {
      intPart = s;
    } else {
      final dots = '.'.allMatches(s).length;
      final commas = ','.allMatches(s).length;
      final after = s.length - sepIdx - 1;
      final both = lastDot != -1 && lastComma != -1;
      final repeated = (dots > 1) || (commas > 1);

      final lastIsDecimal = both ? true : (!repeated && after != 3);
      if (lastIsDecimal) {
        if (after < 1 || after > 2) return null;
        intPart = s.substring(0, sepIdx).replaceAll(RegExp(r'[.,]'), '');
        frac = s.substring(sepIdx + 1);
      } else {
        intPart = s.replaceAll(RegExp(r'[.,]'), ''); // thousands separators
      }
    }
    if (intPart.isEmpty || intPart.length > 9) return null;
    final whole = int.tryParse(intPart);
    if (whole == null) return null;
    final cents = frac.isEmpty ? 0 : int.parse(frac.padRight(2, '0'));
    final total = whole * 100 + cents;
    return total > 0 ? total : null;
  }

  // ───────────────────────── date ─────────────────────────

  static final _isoDate = RegExp(r'\b(20\d{2})[-/.](\d{1,2})[-/.](\d{1,2})\b');
  static final _numDate = RegExp(r'\b(\d{1,2})[-/.](\d{1,2})[-/.](\d{2,4})\b');
  static final _dayMonthName = RegExp(
      r'\b(\d{1,2})(?:st|nd|rd|th)?[\s\-/.]*([A-Za-z\u00C0-\u00FF]{3,9})\.?,?[\s\-/.]*(\d{2,4})\b');
  static final _monthNameDay = RegExp(
      r'\b([A-Za-z\u00C0-\u00FF]{3,9})\.?\s*(\d{1,2})(?:st|nd|rd|th)?,?\s*(\d{4})\b');
  static final _dateAny = RegExp(
      r'\d{1,2}[-/.]\d{1,2}[-/.]\d{2,4}|20\d{2}[-/.]\d{1,2}[-/.]\d{1,2}');

  bool get _monthFirst => countryCode == 'US' || countryCode == 'PH';

  DateTime? _make(int y, int m, int d) {
    if (y < 100) y += 2000;
    if (m < 1 || m > 12 || d < 1 || d > 31) return null;
    final dt = DateTime(y, m, d);
    if (dt.month != m || dt.day != d) return null;
    if (dt.year < now.year - 3) return null;
    if (dt.isAfter(now.add(const Duration(days: 1)))) return null;
    return dt;
  }

  int? _monthIndex(String name) {
    var n = name.toLowerCase();
    const diacritics = {
      'ä': 'a',
      'é': 'e',
      'è': 'e',
      'ê': 'e',
      'û': 'u',
      'ô': 'o',
      'ù': 'u',
      'ç': 'c'
    };
    diacritics.forEach((k, v) => n = n.replaceAll(k, v));
    if (n.startsWith('juin')) return 6;
    if (n.startsWith('juil')) return 7;
    const map = {
      'jan': 1,
      'gen': 1,
      'ene': 1,
      'feb': 2,
      'fev': 2,
      'mar': 3,
      'mrz': 3,
      'apr': 4,
      'avr': 4,
      'abr': 4,
      'may': 5,
      'mai': 5,
      'mag': 5,
      'jun': 6,
      'giu': 6,
      'jul': 7,
      'lug': 7,
      'aug': 8,
      'ago': 8,
      'aou': 8,
      'sep': 9,
      'set': 9,
      'oct': 10,
      'okt': 10,
      'ott': 10,
      'out': 10,
      'nov': 11,
      'dec': 12,
      'dez': 12,
      'dic': 12,
    };
    return n.length >= 3 ? map[n.substring(0, 3)] : null;
  }

  DateTime? _findDate(String text) {
    for (final m in _isoDate.allMatches(text)) {
      final d = _make(int.parse(m.group(1)!), int.parse(m.group(2)!),
          int.parse(m.group(3)!));
      if (d != null) return d;
    }
    for (final m in _numDate.allMatches(text)) {
      final a = int.parse(m.group(1)!);
      final b = int.parse(m.group(2)!);
      final y = int.parse(m.group(3)!);
      DateTime? d;
      if (a > 12) {
        d = _make(y, b, a); // day first
      } else if (b > 12) {
        d = _make(y, a, b); // month first
      } else {
        d = _monthFirst ? _make(y, a, b) : _make(y, b, a);
      }
      if (d != null) return d;
    }
    for (final m in _dayMonthName.allMatches(text)) {
      final mo = _monthIndex(m.group(2)!);
      if (mo == null) continue;
      final d = _make(int.parse(m.group(3)!), mo, int.parse(m.group(1)!));
      if (d != null) return d;
    }
    for (final m in _monthNameDay.allMatches(text)) {
      final mo = _monthIndex(m.group(1)!);
      if (mo == null) continue;
      final d = _make(int.parse(m.group(3)!), mo, int.parse(m.group(2)!));
      if (d != null) return d;
    }
    return null;
  }

  // ───────────────────────── merchant ─────────────────────────

  static final _notMerchant = RegExp(
      r'receipt|invoice|tax|\btel\b|phone|www\.|http|@|date|order|table|cashier|bill\s*no|ntn|gst|vat|thank|welcome|customer',
      caseSensitive: false);

  String? _findMerchant(List<String> rows) {
    for (final row in rows.take(6)) {
      final t = row.trim();
      final letters =
          RegExp(r'[A-Za-z\u00C0-\u00FF\u0600-\u06FF]').allMatches(t).length;
      if (letters < 3) continue;
      if (letters < t.replaceAll(' ', '').length * 0.5) continue;
      if (_notMerchant.hasMatch(t) || _dateAny.hasMatch(t)) continue;
      return _tidy(t);
    }
    return null;
  }

  String _tidy(String s) {
    var out = s
        .replaceAll(RegExp(r"[^\w\s&'.\-\u00C0-\u00FF]"), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (out.length > 40) out = out.substring(0, 40).trim();
    if (out == out.toUpperCase()) {
      out = out
          .split(' ')
          .map((w) => w.isEmpty ? w : w[0] + w.substring(1).toLowerCase())
          .join(' ');
    }
    return out;
  }
}
