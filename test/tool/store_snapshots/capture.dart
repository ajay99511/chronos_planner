import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:chronosky/design_system/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads the fonts a screenshot needs. Without this `flutter test` draws
/// every glyph as a box: Inter (the app's font, every weight it bundles)
/// and the Material icon font from the Flutter SDK.
Future<void> loadSnapshotFonts() async {
  final inter = FontLoader(AppTextStyles.fontFamily);
  for (final weight in [
    'ExtraLight',
    'Regular',
    'Medium',
    'SemiBold',
    'Bold',
    'ExtraBold',
    'Black',
  ]) {
    inter.addFont(rootBundle.load('assets/fonts/Inter-$weight.ttf'));
  }
  await inter.load();

  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
      File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.path;
  // Found by name ignoring case: the file is "MaterialIcons-Regular.otf" in
  // some Flutter caches and all lower case in others, and Linux file names
  // are case-sensitive (this broke CI once).
  final icons = Directory('$flutterRoot/bin/cache/artifacts/material_fonts')
      .listSync()
      .whereType<File>()
      .firstWhere(
        (f) =>
            f.uri.pathSegments.last.toLowerCase() ==
            'materialicons-regular.otf',
      );
  final loader = FontLoader('MaterialIcons')
    ..addFont(
      icons.readAsBytes().then((b) => ByteData.sublistView(b)),
    );
  await loader.load();

  // Chronos shows emoji (task categories, empty states). A phone draws them
  // with Noto Color Emoji (SIL OFL 1.1); the test renderer has no emoji font
  // and would draw boxes. Fetched once into the git-ignored .dart_tool and
  // pinned to a release, so every run draws the same glyphs.
  final emoji = await _notoColorEmoji();
  final emojiLoader = FontLoader('NotoColorEmoji')
    ..addFont(Future.value(ByteData.sublistView(emoji)));
  await emojiLoader.load();
}

const _emojiUrl = 'https://raw.githubusercontent.com/googlefonts/noto-emoji/'
    'v2.047/fonts/NotoColorEmoji.ttf';

Future<Uint8List> _notoColorEmoji() async {
  final cached = File('.dart_tool/store_snapshots/NotoColorEmoji.ttf');
  if (!cached.existsSync() || cached.lengthSync() < 1000000) {
    final client = HttpClient();
    try {
      final response =
          await (await client.getUrl(Uri.parse(_emojiUrl))).close();
      if (response.statusCode != 200) {
        throw StateError('Could not download the emoji font '
            '(HTTP ${response.statusCode}) from $_emojiUrl');
      }
      final bytes = await response.fold<BytesBuilder>(
        BytesBuilder(),
        (b, chunk) => b..add(chunk),
      );
      await cached.parent.create(recursive: true);
      await cached.writeAsBytes(bytes.takeBytes());
    } finally {
      client.close();
    }
  }
  return cached.readAsBytes();
}

/// Draws the widget under [key] at [pixelRatio] and writes it as a PNG.
Future<File> capturePng(
  WidgetTester tester,
  GlobalKey key,
  String path, {
  required double pixelRatio,
}) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  late File file;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    final rgba = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final png = encodeRgbPng(
      rgba!.buffer.asUint8List(),
      image.width,
      image.height,
    );
    image.dispose();
    file = File(path);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(png);
  });
  return file;
}

/// A 24-bit PNG (RGB, no alpha) from raw RGBA pixels.
///
/// Google Play accepts screenshots and the feature graphic only as JPEG or
/// 24-bit PNG without an alpha channel; Flutter's own PNG encoder always
/// writes RGBA. Every pixel here is opaque (the backdrop fills the frame),
/// so dropping alpha changes nothing visible.
Uint8List encodeRgbPng(Uint8List rgba, int width, int height) {
  final raw = BytesBuilder(copy: false);
  final row = Uint8List(1 + width * 3);
  for (var y = 0; y < height; y++) {
    row[0] = 0; // filter: none
    for (var x = 0; x < width; x++) {
      final i = (y * width + x) * 4;
      row[1 + x * 3] = rgba[i];
      row[2 + x * 3] = rgba[i + 1];
      row[3 + x * 3] = rgba[i + 2];
    }
    raw.add(Uint8List.fromList(row));
  }

  final out = BytesBuilder();
  out.add(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  void chunk(String type, List<int> data) {
    final body = [...type.codeUnits, ...data];
    out
      ..add(_u32(data.length))
      ..add(body)
      ..add(_u32(_crc32(body)));
  }

  chunk('IHDR', [
    ..._u32(width),
    ..._u32(height),
    8, // bit depth
    2, // colour type: truecolour (RGB)
    0, 0, 0, // compression, filter, interlace
  ]);
  chunk('IDAT', ZLibEncoder(level: 9).convert(raw.takeBytes()));
  chunk('IEND', const []);
  return out.takeBytes();
}

List<int> _u32(int v) =>
    [(v >> 24) & 0xFF, (v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF];

final List<int> _crcTable = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int _crc32(List<int> bytes) {
  var c = 0xFFFFFFFF;
  for (final b in bytes) {
    c = _crcTable[(c ^ b) & 0xFF] ^ (c >> 8);
  }
  return c ^ 0xFFFFFFFF;
}
