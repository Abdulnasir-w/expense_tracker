import 'dart:math' as math;
import 'package:intl/intl.dart';

/// Money formatting with a user-selectable default currency.
///
/// `format(minor)` uses [defaultCode], which the profile controller keeps in
/// sync with the currency chosen in Settings. Pass a code to override it
/// (e.g. an account in another currency).
class CurrencyFormatter {
  CurrencyFormatter._();

  /// Currency used when no code is passed.
  static String defaultCode = 'USD';

  static const _symbols = <String, String>{
    'USD': r'$',
    'EUR': '€',
    'GBP': '£',
    'PKR': 'Rs',
    'INR': '₹',
    'CNY': '¥',
    'JPY': '¥',
    'TRY': '₺',
    'CAD': r'CA$',
    'AUD': r'A$',
    'AED': 'AED',
    'SAR': 'SAR',
    'BDT': 'Tk',
  };

  static const _zeroDigits = {'JPY', 'KRW', 'VND'};
  static const _threeDigits = {'KWD', 'BHD', 'OMR'};

  /// "$", "Rs", "€" ... or the code itself when no symbol is known.
  static String symbolFor([String? code]) {
    final c = code ?? defaultCode;
    return _symbols[c] ?? c;
  }

  static int digitsFor([String? code]) {
    final c = code ?? defaultCode;
    if (_zeroDigits.contains(c)) return 0;
    if (_threeDigits.contains(c)) return 3;
    return 2;
  }

  static double _factor(String? code) =>
      math.pow(10, digitsFor(code)).toDouble();

  /// 125050 + "PKR" -> "Rs 1,250.50"; 125050 + "USD" -> "$1,250.50"
  static String format(int minor, [String? code]) {
    final c = code ?? defaultCode;
    final digits = digitsFor(c);
    final value = minor.abs() / _factor(c);
    final pattern = digits > 0 ? '#,##0.${'0' * digits}' : '#,##0';
    final number = NumberFormat(pattern).format(value);
    final sym = symbolFor(c);
    final sep = sym.length >= 2 ? ' ' : '';
    return '${minor < 0 ? '-' : ''}$sym$sep$number';
  }

  /// 4500000 -> "$45K", 125000000 -> "$1.3M"
  static String formatCompact(int minor, [String? code]) {
    final c = code ?? defaultCode;
    final value = minor.abs() / _factor(c);
    String trim(double v) =>
        v.toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '');

    String body;
    if (value >= 1e9) {
      body = '${trim(value / 1e9)}B';
    } else if (value >= 1e6) {
      body = '${trim(value / 1e6)}M';
    } else if (value >= 1e3) {
      body = '${trim(value / 1e3)}K';
    } else {
      body =
          value % 1 == 0 ? value.toStringAsFixed(0) : value.toStringAsFixed(2);
    }
    final sym = symbolFor(c);
    final sep = sym.length >= 2 ? ' ' : '';
    return '${minor < 0 ? '-' : ''}$sym$sep$body';
  }

  /// 125050 -> 1250.5
  static double toMajor(int minor, [String? code]) => minor / _factor(code);

  /// 1250.5 -> 125050
  static int toMinor(double major, [String? code]) =>
      (major * _factor(code)).round();
}
