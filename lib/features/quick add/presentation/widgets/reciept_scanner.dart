import 'dart:ui' show PlatformDispatcher;

import 'package:expense_tracker/core/scan/receipt_parser.dart';
import 'package:expense_tracker/core/security/app_lock_controller.dart';
import 'package:expense_tracker/features/quick%20add/presentation/controller/quick_suggestions.dart';
import 'package:expense_tracker/features/transactions/domain/entities/transaction_entity.dart';
import 'package:expense_tracker/features/transactions/presentation/model/transaction_prefill.dart';
import 'package:expense_tracker/features/transactions/presentation/screens/transaction_form_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

/// Captures a receipt photo and reads it on the device. No network, no
/// account: text recognition and the document scanner both run locally.
class ReceiptScanner {
  /// Opens Google's document scanner (edge detection, crop, gallery import).
  /// If it is unavailable (no Google Play services), falls back to the camera.
  /// Returns the image path, or null if the user cancelled.
  Future<String?> capture() async {
    try {
      final scanner = DocumentScanner(
        options: DocumentScannerOptions(
          documentFormats: {
            DocumentFormat.jpeg,
            DocumentFormat.pdf,
          },
          mode: ScannerMode.full,
          pageLimit: 1,
          isGalleryImport: true,
        ),
      );
      final result = await scanner.scanDocument();
      await scanner.close();
      final dynamic images = result.images;
      if (images is List && images.isNotEmpty) return images.first as String;
      return null;
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('cancel')) return null;
      final shot = await ImagePicker().pickImage(
        source: ImageSource.camera,
        maxWidth: 1800,
        imageQuality: 85,
      );
      return shot?.path;
    }
  }

  Future<ParsedReceipt> read(String imagePath, {String? countryCode}) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final text =
          await recognizer.processImage(InputImage.fromFilePath(imagePath));
      final lines = <OcrLine>[
        for (final b in text.blocks)
          for (final l in b.lines)
            OcrLine(l.text,
                top: l.boundingBox.top,
                bottom: l.boundingBox.bottom,
                left: l.boundingBox.left),
      ];
      return ReceiptParser(countryCode: countryCode).parse(lines);
    } finally {
      await recognizer.close();
    }
  }
}

/// Scan -> read -> open the transaction form with everything prefilled.
/// Call with `ProviderScope.containerOf(context)`.
Future<void> scanReceiptFlow(
    BuildContext context, ProviderContainer container) async {
  container.read(appLockProvider.notifier).skipNextLock();
  final scanner = ReceiptScanner();
  final path = await scanner.capture();
  if (path == null || !context.mounted) return;

  showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (_) => const PopScope(canPop: false, child: _ReadingDialog()),
  );

  var parsed = const ParsedReceipt();
  try {
    parsed = await scanner.read(path,
        countryCode: PlatformDispatcher.instance.locale.countryCode);
  } catch (_) {
    // Fall through with an empty result: the user still gets the photo
    // attached and can type the amount.
  }
  if (!context.mounted) return;
  Navigator.of(context, rootNavigator: true).pop();
  HapticFeedback.mediumImpact();

  final categoryId =
      container.read(categorySuggesterProvider).suggest(title: parsed.merchant);

  await Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute(
      builder: (_) => TransactionFormScreen(
        prefill: TransactionPrefill(
          type: TransactionType.expense,
          title: parsed.merchant,
          amountMinor: parsed.amountMinor,
          date: parsed.date,
          categoryId: categoryId,
          receiptPath: path,
          fromScan: true,
        ),
      ),
    ),
  );
}

class _ReadingDialog extends StatelessWidget {
  const _ReadingDialog();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 26,
              height: 26,
              child:
                  CircularProgressIndicator(strokeWidth: 3, color: cs.primary),
            ),
            const SizedBox(width: 18),
            Text('Reading receipt…',
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}
