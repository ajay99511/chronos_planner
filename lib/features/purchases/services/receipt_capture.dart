import 'package:chronosky/core/result.dart';

/// Where receipt text comes from.
enum ReceiptSource {
  /// A new photo from the camera.
  camera,

  /// An existing photo or screenshot.
  gallery,

  /// A PDF invoice with a text layer.
  pdf,
}

/// Turns a receipt the user chooses into text, on the device.
///
/// One seam for every platform plugin involved — the image and file pickers,
/// on-device OCR and PDF text extraction — so the import flow can be tested
/// with a fake and so nothing about a receipt ever leaves the phone: there is
/// no network call anywhere behind this interface.
abstract interface class ReceiptCapture {
  /// The sources this platform can offer. OCR is Android and iOS only, so a
  /// desktop build offers PDFs (and pasted text, which needs no capture).
  Set<ReceiptSource> get supported;

  /// Asks the user for a receipt from [source] and returns its text.
  ///
  /// Null when the user cancelled the picker, which is not an error. A
  /// [Failure] carries a message fit to show the user as is.
  Future<Result<String>?> capture(ReceiptSource source);
}

/// A [ReceiptCapture] that offers nothing: for platforms with no pickers,
/// and for tests that are not about importing.
class UnsupportedReceiptCapture implements ReceiptCapture {
  const UnsupportedReceiptCapture();

  @override
  Set<ReceiptSource> get supported => const {};

  @override
  Future<Result<String>?> capture(ReceiptSource source) async => const Failure(
        ValidationFailure('This device cannot read receipts.'),
      );
}
