import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';

import 'package:chronosky/core/result.dart';
import 'package:chronosky/core/services/logger.dart';
import 'package:chronosky/core/services/receipt_capture.dart';
import 'package:chronosky/data/receipts/ocr_layout.dart';

/// Reads receipts with the device's own pickers, ML Kit's on-device text
/// recogniser, and PDFium.
///
/// Platform wiring only, and so verified on a device rather than in tests:
/// every decision about what the text *means* is in `receipt_parser.dart`,
/// and how OCR fragments become rows is in `ocr_layout.dart`, both pure and
/// unit-tested.
///
/// ## Privacy
/// Nothing here touches the network. ML Kit's Latin model is bundled in the
/// app, and PDFium runs in-process. Picked images and PDFs are copied into the
/// app's cache by the pickers; those copies are deleted as soon as their text
/// has been read, so a receipt photo does not linger on the device.
class DeviceReceiptCapture implements ReceiptCapture {
  DeviceReceiptCapture(this._logger);

  final Logger _logger;

  /// Pages read from a PDF. Invoices are one or two pages; a cap stops a
  /// mis-picked 400-page manual from stalling the import.
  static const int maxPdfPages = 10;

  /// Longest image edge handed to OCR. Large enough for small receipt type,
  /// small enough that a 50-megapixel photo does not exhaust memory.
  static const double maxImageEdge = 2400;

  static bool get _ocrAvailable =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  @override
  Set<ReceiptSource> get supported => {
        if (_ocrAvailable) ...{ReceiptSource.camera, ReceiptSource.gallery},
        if (!kIsWeb) ReceiptSource.pdf,
      };

  @override
  Future<Result<String>?> capture(ReceiptSource source) async {
    try {
      return switch (source) {
        ReceiptSource.camera => await _fromImage(ImageSource.camera),
        ReceiptSource.gallery => await _fromImage(ImageSource.gallery),
        ReceiptSource.pdf => await _fromPdf(),
      };
    } catch (e, stackTrace) {
      _logger.error(
        'Could not read a receipt from ${source.name}',
        e,
        stackTrace,
      );
      return const Failure(
        UnknownFailure('Could not read that receipt. Try again, or paste the '
            'order text instead.'),
      );
    }
  }

  Future<Result<String>?> _fromImage(ImageSource source) async {
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: maxImageEdge,
      maxHeight: maxImageEdge,
    );
    if (picked == null) return null;

    final recognizer = TextRecognizer();
    try {
      final recognized =
          await recognizer.processImage(InputImage.fromFilePath(picked.path));
      final rows = rowsFromFragments([
        for (final block in recognized.blocks)
          for (final line in block.lines)
            OcrFragment(
              text: line.text,
              left: line.boundingBox.left,
              top: line.boundingBox.top,
              bottom: line.boundingBox.bottom,
            ),
      ]);
      if (rows.isEmpty) {
        return const Failure(
          ValidationFailure('No text found in that photo. Try again in good '
              'light, with the whole receipt flat and in frame.'),
        );
      }
      return Success(rows.join('\n'));
    } finally {
      await recognizer.close();
      await _discardCopy(picked.path);
    }
  }

  Future<Result<String>?> _fromPdf() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );
    final path = picked?.files.singleOrNull?.path;
    if (path == null) return null;

    await pdfrxFlutterInitialize();
    PdfDocument? document;
    try {
      document = await PdfDocument.openFile(
        path,
        // A password-protected invoice cannot be read without asking for the
        // password, which is more friction than this flow is worth.
        passwordProvider: () => null,
      );
      final pages = document.pages.take(maxPdfPages);
      final text = StringBuffer();
      for (final page in pages) {
        final raw = await page.loadText();
        if (raw != null) text.writeln(raw.fullText);
      }
      final result = text.toString().trim();
      if (result.isEmpty) {
        // A scanned invoice is a picture inside a PDF: there is no text layer
        // to extract.
        return const Failure(
          ValidationFailure('That PDF has no readable text — it is probably a '
              'scan. Take a photo of it instead.'),
        );
      }
      return Success(result);
    } on PdfPasswordException {
      return const Failure(
        ValidationFailure('That PDF is password-protected, so it cannot be '
            'read. Paste the order text instead.'),
      );
    } finally {
      await document?.dispose();
      await _discardCopy(path);
    }
  }

  /// Deletes a picker's cached copy of the receipt, and only that: a path
  /// outside the app's temporary directory is the user's own file.
  Future<void> _discardCopy(String path) async {
    try {
      final temp = (await getTemporaryDirectory()).path;
      if (!p.isWithin(temp, path)) return;
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (e) {
      _logger.debug('Could not delete a cached receipt copy: $e');
    }
  }
}
