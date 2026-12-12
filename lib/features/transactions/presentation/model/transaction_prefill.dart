import '../../domain/entities/transaction_entity.dart';

/// Values that open the transaction form already filled in, e.g. from a
/// scanned receipt or from Quick Add's "More details".
class TransactionPrefill {
  const TransactionPrefill({
    this.type,
    this.title,
    this.amountMinor,
    this.date,
    this.categoryId,
    this.accountId,
    this.receiptPath,
    this.fromScan = false,
  });

  final TransactionType? type;
  final String? title;
  final int? amountMinor;
  final DateTime? date;
  final String? categoryId;
  final String? accountId;

  /// A photo to attach as a receipt (copied into app storage by the form).
  final String? receiptPath;

  /// Shows the "scanned from receipt, please check" banner.
  final bool fromScan;
}
