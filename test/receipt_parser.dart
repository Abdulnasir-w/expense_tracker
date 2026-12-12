import 'package:expense_tracker/core/scan/receipt_parser.dart';
import 'package:flutter_test/flutter_test.dart';

/// Builds OCR lines: each inner list is one visual row, cells left to right.
List<OcrLine> receipt(List<List<String>> rows) {
  final out = <OcrLine>[];
  for (var i = 0; i < rows.length; i++) {
    final y = i * 30.0;
    for (var j = 0; j < rows[i].length; j++) {
      out.add(OcrLine(rows[i][j], top: y, bottom: y + 20, left: j * 200.0));
    }
  }
  return out;
}

void main() {
  final now = DateTime(2026, 12, 6);

  test('US receipt: total, MM/DD date, merchant', () {
    final r = ReceiptParser(countryCode: 'US', now: now).parse(receipt([
      ['WHOLE FOODS MARKET'],
      ['123 Main St'],
      ['12/04/2026 14:32'],
      ['Subtotal', '\$11.99'],
      ['Tax', '\$1.00'],
      ['TOTAL', '\$12.99'],
      ['Visa **** 4242', '\$12.99'],
    ]));
    expect(r.amountMinor, 1299);
    expect(r.date, DateTime(2026, 12, 4));
    expect(r.merchant, 'Whole Foods Market');
  });

  test('German receipt: 1.234,50 and DD.MM.YYYY', () {
    final r = ReceiptParser(countryCode: 'DE', now: now).parse(receipt([
      ['Baumarkt Schmidt GmbH'],
      ['Datum: 03.12.2026'],
      ['Zwischensumme', '1.100,00'],
      ['MwSt 19%', '134,50'],
      ['SUMME EUR', '1.234,50'],
    ]));
    expect(r.amountMinor, 123450);
    expect(r.date, DateTime(2026, 12, 3));
  });

  test('French thousands with spaces', () {
    final r = ReceiptParser(countryCode: 'FR', now: now).parse(receipt([
      ['Boulangerie Dupont'],
      ['TOTAL A PAYER', '1 234,50'],
    ]));
    expect(r.amountMinor, 123450);
  });

  test('Whole-number total (no decimals) like 1,250', () {
    final r = ReceiptParser(countryCode: 'PK', now: now).parse(receipt([
      ['Al-Fatah Store'],
      ['5 Dec 2026'],
      ['Item 1', '500'],
      ['TOTAL', '1,250'],
      ['Cash', '2,000'],
      ['Change', '750'],
    ]));
    expect(r.amountMinor, 125000);
    expect(r.date, DateTime(2026, 12, 5));
  });

  test('Never picks the subtotal, tax or change as the total', () {
    final r = ReceiptParser(countryCode: 'GB', now: now).parse(receipt([
      ['Pret A Manger'],
      ['Subtotal', '8.00'],
      ['VAT 20%', '1.60'],
      ['Total', '9.60'],
      ['Cash tendered', '20.00'],
      ['Change', '10.40'],
    ]));
    expect(r.amountMinor, 960);
  });

  test('Falls back to the largest amount when there is no TOTAL row', () {
    final r = ReceiptParser(countryCode: 'US', now: now).parse(receipt([
      ['Corner Cafe'],
      ['Latte', '4.50'],
      ['Muffin', '3.25'],
      ['7.75'],
    ]));
    expect(r.amountMinor, 775);
  });

  test('Ambiguous 04/12/2026 follows the country', () {
    final us = ReceiptParser(countryCode: 'US', now: now).parse(receipt([
      ['Shop'],
      ['04/12/2026'],
      ['TOTAL', '5.00']
    ]));
    final de = ReceiptParser(countryCode: 'DE', now: now).parse(receipt([
      ['Shop'],
      ['04/12/2026'],
      ['TOTAL', '5.00']
    ]));
    expect(us.date, DateTime(2026, 4, 12));
    expect(de.date, DateTime(2026, 12, 4));
  });

  test('Empty input returns nothing', () {
    final r = ReceiptParser(now: now).parse(const []);
    expect(r.foundAnything, isFalse);
  });
}
