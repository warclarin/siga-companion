// Makes the app and notification icons, and the pictures for Google Play, from
// the logo in lib/core/widgets/app_logo.dart. Run from the project folder:
//
//   flutter test tool/generate_icons.dart

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:siga_companion/core/widgets/app_logo.dart';

const _android = 'android/app/src/main/res';
const _ios = 'ios/Runner/Assets.xcassets';
const _play = 'docs/google-play';

void main() => test('generate icons', () async {
  const densities = {
    'mdpi': 1.0,
    'hdpi': 1.5,
    'xhdpi': 2.0,
    'xxhdpi': 3.0,
    'xxxhdpi': 4.0,
  };
  for (final MapEntry(key: name, value: scale) in densities.entries) {
    final folder = '$_android/mipmap-$name';
    // For Android 7. Later versions cut their own shape from the two below.
    await _savePng('$folder/ic_launcher.png', 48 * scale, _rounded);
    await _savePng(
      '$folder/ic_launcher_foreground.png',
      108 * scale,
      (canvas) => _adaptive(canvas, paintLogoBill),
    );
    await _savePng(
      '$folder/ic_launcher_monochrome.png',
      108 * scale,
      (canvas) => _adaptive(canvas, (c) => paintLogoBill(c, oneColor: true)),
    );
    // Android colours it, and shows it in the status bar.
    final drawables = Directory('$_android/drawable-$name')..createSync();
    await _savePng(
      '${drawables.path}/ic_notification.png',
      24 * scale,
      _notification,
    );
  }

  final icons = Directory('$_ios/AppIcon.appiconset');
  final contents = jsonDecode(
    File('${icons.path}/Contents.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  for (final icon in (contents['images'] as List).cast<Map>()) {
    final points = double.parse((icon['size'] as String).split('x').first);
    final scale = double.parse((icon['scale'] as String).split('x').first);
    await _saveOpaquePng('${icons.path}/${icon['filename']}', points * scale);
  }

  for (final (suffix, scale) in [('', 1), ('@2x', 2), ('@3x', 3)]) {
    await _savePng(
      '$_ios/LaunchImage.imageset/LaunchImage$suffix.png',
      96.0 * scale,
      _rounded,
    );
  }

  // Google rounds the corners itself.
  await _savePng('$_play/icon-512.png', 512, _full);
  final font = File('assets/fonts/Manrope.ttf').readAsBytesSync();
  await (FontLoader(
    'Manrope',
  )..addFont(Future.value(ByteData.sublistView(font)))).load();
  final recorder = PictureRecorder();
  _feature(Canvas(recorder));
  await _writeOpaquePng(
    '$_play/feature-1024x500.png',
    await recorder.endRecording().toImage(1024, 500),
  );
});

/// The wide picture at the top of the Google Play page.
void _feature(Canvas canvas) {
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, 1024, 500),
    Paint()..color = const Color(0xFFF7F6F3),
  );
  canvas
    ..save()
    ..translate(96, 130)
    ..scale(2.4);
  _rounded(canvas);
  canvas.restore();
  void text(String words, double top, double size, int weight, Color color) {
    final builder = ParagraphBuilder(ParagraphStyle(fontFamily: 'Manrope'))
      ..pushStyle(
        TextStyle(
          color: color,
          fontSize: size,
          height: 1.25,
          fontVariations: [FontVariation.weight(weight.toDouble())],
        ),
      )
      ..addText(words);
    canvas.drawParagraph(
      builder.build()..layout(const ParagraphConstraints(width: 560)),
      Offset(400, top),
    );
  }

  text('SIGA Companion', 150, 60, 700, const Color(0xFF231F1A));
  text(
    'All your electric bills, for every house, in one place.',
    240,
    34,
    500,
    const Color(0xFF625E57),
  );
}

void _full(Canvas canvas) {
  paintLogoBackground(canvas);
  paintLogoBill(canvas);
}

void _rounded(Canvas canvas) {
  canvas.clipRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(0, 0, 100, 100),
      const Radius.circular(100 * logoCorner),
    ),
  );
  _full(canvas);
}

/// The bill alone, filling the height of the small icon.
void _notification(Canvas canvas) {
  canvas
    ..translate(50, 50)
    ..scale(1.6)
    ..translate(-50, -50);
  paintLogoBill(canvas, oneColor: true);
}

/// Android shows only the middle 72 of an adaptive icon's 108 units.
void _adaptive(Canvas canvas, void Function(Canvas) draw) {
  canvas
    ..translate(50, 50)
    ..scale(72 / 108)
    ..translate(-50, -50);
  draw(canvas);
}

Future<Image> _render(double pixels, void Function(Canvas) draw) {
  final recorder = PictureRecorder();
  draw(Canvas(recorder)..scale(pixels / 100));
  return recorder.endRecording().toImage(pixels.round(), pixels.round());
}

Future<void> _savePng(
  String path,
  double pixels,
  void Function(Canvas) draw,
) async {
  final image = await _render(pixels, draw);
  final data = await image.toByteData(format: ImageByteFormat.png);
  File(path).writeAsBytesSync(Uint8List.sublistView(data!));
}

/// The App Store refuses icons with a transparency channel, which Flutter's
/// own PNGs always have, so this writes a plain RGB one.
Future<void> _saveOpaquePng(String path, double pixels) async =>
    _writeOpaquePng(path, await _render(pixels, _full));

Future<void> _writeOpaquePng(String path, Image image) async {
  final rgba = (await image.toByteData())!;
  final rows = BytesBuilder();
  for (var y = 0; y < image.height; y++) {
    rows.addByte(0); // No row filter.
    for (var x = 0; x < image.width; x++) {
      final i = (y * image.width + x) * 4;
      for (var channel = 0; channel < 3; channel++) {
        rows.addByte(rgba.getUint8(i + channel));
      }
    }
  }
  final header = ByteData(13)
    ..setUint32(0, image.width)
    ..setUint32(4, image.height)
    ..setUint8(8, 8) // Bits per channel.
    ..setUint8(9, 2); // RGB.
  final png = BytesBuilder()
    ..add([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
    ..add(_chunk('IHDR', Uint8List.sublistView(header)))
    ..add(_chunk('IDAT', ZLibCodec(level: 9).encode(rows.takeBytes())))
    ..add(_chunk('IEND', const []));
  File(path).writeAsBytesSync(png.takeBytes());
}

List<int> _chunk(String type, List<int> data) {
  final body = [...ascii.encode(type), ...data];
  return [..._uint32(data.length), ...body, ..._uint32(_crc32(body))];
}

Uint8List _uint32(int value) =>
    Uint8List.sublistView(ByteData(4)..setUint32(0, value));

int _crc32(List<int> bytes) {
  var crc = 0xFFFFFFFF;
  for (final byte in bytes) {
    crc ^= byte;
    for (var bit = 0; bit < 8; bit++) {
      crc = crc.isOdd ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}
