import 'dart:ui' show PlatformDispatcher;

import 'package:intl/intl.dart';

/// Money formatting that follows the user's region.
///
/// Storage rule (important): every amount is stored as `major * 100`, for ALL
/// currencies, so the whole app can share one conversion. Currencies without
/// decimals (JPY, KRW...) simply display without them.
///
/// Display follows the device locale: "$1,234.50" in the US, "1.234,50 €" in
/// Germany, "1 234,50 €" in France.
class CurrencyFormatter {
  CurrencyFormatter._();

  /// Currency used when no code is passed. Kept in sync with the profile.
  static String defaultCode = 'USD';

  static String _locale = 'en_US';
  static final Map<String, NumberFormat> _cache = {};

  /// Call once in main() so numbers use the device's regional format.
  static void useDeviceLocale() {
    try {
      _locale = Intl.canonicalizedLocale(
          PlatformDispatcher.instance.locale.toString());
      _cache.clear();
    } catch (_) {
      _locale = 'en_US';
    }
  }

  static const _symbols = <String, String>{
    'USD': r'$',
    'EUR': '€',
    'GBP': '£',
    'JPY': '¥',
    'CNY': 'CN¥',
    'INR': '₹',
    'PKR': 'Rs',
    'BDT': 'Tk',
    'LKR': 'Rs',
    'NPR': 'Rs',
    'CAD': r'CA$',
    'AUD': r'A$',
    'NZD': r'NZ$',
    'HKD': r'HK$',
    'SGD': r'S$',
    'TWD': r'NT$',
    'MXN': r'MX$',
    'BRL': r'R$',
    'ARS': r'AR$',
    'CLP': r'CL$',
    'COP': r'CO$',
    'PEN': 'S/',
    'CHF': 'CHF',
    'SEK': 'kr',
    'NOK': 'kr',
    'DKK': 'kr',
    'ISK': 'kr',
    'PLN': 'zł',
    'CZK': 'Kč',
    'HUF': 'Ft',
    'RON': 'lei',
    'BGN': 'лв',
    'TRY': '₺',
    'UAH': '₴',
    'RUB': '₽',
    'GEL': '₾',
    'KZT': '₸',
    'ILS': '₪',
    'EGP': 'E£',
    'MAD': 'MAD',
    'NGN': '₦',
    'KES': 'KSh',
    'ZAR': 'R',
    'KRW': '₩',
    'THB': '฿',
    'VND': '₫',
    'IDR': 'Rp',
    'MYR': 'RM',
    'PHP': '₱',
    'AED': 'AED',
    'SAR': 'SAR',
    'QAR': 'QAR',
    'KWD': 'KWD',
    'OMR': 'OMR',
    'JOD': 'JOD',
  };

  static const _noDecimals = {'JPY', 'KRW', 'VND', 'CLP', 'ISK', 'HUF'};

  /// "$", "€", "Rs"... or the code itself when no symbol is known.
  static String symbolFor([String? code]) {
    final c = code ?? defaultCode;
    return _symbols[c] ?? c;
  }

  /// Decimals shown on screen (not how amounts are stored).
  static int digitsFor([String? code]) =>
      _noDecimals.contains(code ?? defaultCode) ? 0 : 2;

  static NumberFormat _nf(String code) {
    return _cache.putIfAbsent('$_locale|$code', () {
      try {
        return NumberFormat.currency(
            locale: _locale,
            symbol: symbolFor(code),
            decimalDigits: digitsFor(code));
      } catch (_) {
        return NumberFormat.currency(
            locale: 'en_US',
            symbol: symbolFor(code),
            decimalDigits: digitsFor(code));
      }
    });
  }

  /// 125050 + "EUR" -> "€1,250.50" (US) or "1.250,50 €" (Germany)
  static String format(int minor, [String? code]) {
    final c = code ?? defaultCode;
    var s = _nf(c).format(minor.abs() / 100);
    // Word-like symbols read better with a space: "Rs 1,250" not "Rs1,250".
    final sym = symbolFor(c);
    if (sym.length >= 2 && RegExp(r'^[A-Za-z]').hasMatch(sym)) {
      final i = s.indexOf(sym);
      if (i == 0 &&
          s.length > sym.length &&
          RegExp(r'\d').hasMatch(s[sym.length])) {
        s = '$sym\u00A0${s.substring(sym.length)}';
      }
    }
    return minor < 0 ? '-$s' : s;
  }

  /// 4500000 -> "$45K", 125000000 -> "$1.3M"
  static String formatCompact(int minor, [String? code]) {
    final c = code ?? defaultCode;
    final value = minor.abs() / 100;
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
    final sep = sym.length >= 2 ? '\u00A0' : '';
    return '${minor < 0 ? '-' : ''}$sym$sep$body';
  }

  /// 125050 -> 1250.5
  static double toMajor(int minor, [String? code]) => minor / 100;

  /// 1250.5 -> 125050
  static int toMinor(double major, [String? code]) => (major * 100).round();
}
