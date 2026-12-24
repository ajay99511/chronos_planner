import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/core/result.dart';
import 'package:chronosky/features/purchases/services/receipt_capture.dart';
import 'package:chronosky/design_system/app_theme.dart';

/// Chooses where a receipt comes from and returns its text.
///
/// Stays open while a receipt is being read and when reading fails, so the
/// user can try another source without starting over; closes with the text
/// once there is some. What the text means is decided afterwards, on the
/// review screen.
class ReceiptImportSheet extends StatefulWidget {
  const ReceiptImportSheet({super.key});

  /// Resolves to the receipt's text, or null when the user backed out.
  static Future<String?> show(BuildContext context) =>
      showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => const ReceiptImportSheet(),
      );

  /// Longest pasted text accepted. An order email is a few kilobytes; this
  /// bounds the parser's work if something enormous is pasted by mistake.
  static const int maxPastedLength = 50000;

  @override
  State<ReceiptImportSheet> createState() => _ReceiptImportSheetState();
}

class _ReceiptImportSheetState extends State<ReceiptImportSheet> {
  final TextEditingController _pasted = TextEditingController();
  bool _pasting = false;
  ReceiptSource? _reading;
  String? _error;

  @override
  void dispose() {
    _pasted.dispose();
    super.dispose();
  }

  Future<void> _capture(ReceiptSource source) async {
    setState(() {
      _reading = source;
      _error = null;
    });
    final result = await context.read<ReceiptCapture>().capture(source);
    if (!mounted) return;
    switch (result) {
      case null:
        setState(() => _reading = null);
      case Success(:final value):
        Navigator.of(context).pop(value);
      case Failure(:final failure):
        setState(() {
          _reading = null;
          _error = failure.message;
        });
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (!mounted) return;
    if (text == null || text.trim().isEmpty) {
      setState(() => _error = 'The clipboard has no text in it.');
      return;
    }
    _pasted.text = text.length > ReceiptImportSheet.maxPastedLength
        ? text.substring(0, ReceiptImportSheet.maxPastedLength)
        : text;
    setState(() => _error = null);
  }

  void _readPasted() {
    final text = _pasted.text.trim();
    if (text.isEmpty) {
      setState(
        () => _error = 'Paste the text of an order email or receipt '
            'first.',
      );
      return;
    }
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    final supported = context.read<ReceiptCapture>().supported;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Material(
        color: AppColors.background,
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
          side: BorderSide(color: Colors.white10),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.9,
          ),
          child: SingleChildScrollView(
            padding: AppResponsive.screenPadding(context),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Add from a receipt',
                        style: AppTextStyles.heading3,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, color: Colors.white54),
                    ),
                  ],
                ),
                Text(
                  'Read on this device — nothing is uploaded. You can check '
                  'and edit everything before it is saved.',
                  style: AppTextStyles.bodySmall
                      .copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.md),
                if (_pasting) ..._pasteForm() else ..._sources(supported),
                if (_error != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _error!,
                      key: const Key('receipt-import-error'),
                      style: AppTextStyles.bodySmall
                          .copyWith(color: Colors.redAccent),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _sources(Set<ReceiptSource> supported) {
    final busy = _reading != null;
    Widget option({
      required Key key,
      required IconData icon,
      required String title,
      required String subtitle,
      required VoidCallback onTap,
      bool reading = false,
    }) =>
        ListTile(
          key: key,
          enabled: !busy,
          contentPadding: EdgeInsets.zero,
          leading: reading
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.neonBlue.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(icon, color: AppColors.accentText),
                ),
          title: Text(
            reading ? 'Reading…' : title,
            style: AppTextStyles.body,
          ),
          subtitle: Text(
            subtitle,
            style: AppTextStyles.bodySmall
                .copyWith(color: AppColors.textSecondary),
          ),
          onTap: onTap,
        );

    return [
      if (supported.contains(ReceiptSource.camera))
        option(
          key: const Key('receipt-source-camera'),
          icon: Icons.photo_camera_outlined,
          title: 'Scan a paper receipt',
          subtitle: 'Lay it flat in good light',
          reading: _reading == ReceiptSource.camera,
          onTap: () => _capture(ReceiptSource.camera),
        ),
      if (supported.contains(ReceiptSource.gallery))
        option(
          key: const Key('receipt-source-gallery'),
          icon: Icons.image_outlined,
          title: 'Choose a photo or screenshot',
          subtitle: 'A receipt, or an order page you captured',
          reading: _reading == ReceiptSource.gallery,
          onTap: () => _capture(ReceiptSource.gallery),
        ),
      if (supported.contains(ReceiptSource.pdf))
        option(
          key: const Key('receipt-source-pdf'),
          icon: Icons.picture_as_pdf_outlined,
          title: 'Import a PDF',
          subtitle: 'An invoice, or a saved or scanned order page',
          reading: _reading == ReceiptSource.pdf,
          onTap: () => _capture(ReceiptSource.pdf),
        ),
      option(
        key: const Key('receipt-source-paste'),
        icon: Icons.content_paste_rounded,
        title: 'Paste order text',
        subtitle: 'An order email or order page, copied and pasted here',
        onTap: () => setState(() {
          _pasting = true;
          _error = null;
        }),
      ),
    ];
  }

  List<Widget> _pasteForm() => [
        TextField(
          key: const Key('receipt-paste-field'),
          controller: _pasted,
          autofocus: true,
          minLines: 6,
          maxLines: 12,
          maxLength: ReceiptImportSheet.maxPastedLength,
          keyboardType: TextInputType.multiline,
          decoration: const InputDecoration(
            labelText: 'Order email or receipt text',
            alignLabelWithHint: true,
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          alignment: WrapAlignment.end,
          children: [
            TextButton(
              key: const Key('receipt-paste-back'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.accentText,
              ),
              onPressed: () => setState(() {
                _pasting = false;
                _error = null;
              }),
              child: const Text('Back'),
            ),
            OutlinedButton.icon(
              key: const Key('receipt-paste-clipboard'),
              onPressed: _pasteFromClipboard,
              // The theme's indigo is 2.8:1 as text; these need 4.5.
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.accentText,
              ),
              icon: const Icon(Icons.content_paste_rounded, size: 18),
              label: const Text('Paste'),
            ),
            FilledButton(
              key: const Key('receipt-paste-read'),
              onPressed: _readPasted,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.action,
                foregroundColor: AppColors.onAction,
              ),
              child: const Text('Read'),
            ),
          ],
        ),
      ];
}
