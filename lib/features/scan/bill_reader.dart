import 'dart:math';
import 'dart:ui' show Rect;

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'bill_parser.dart';

/// Reads the text on a photo. It happens on the phone: the app comes with what
/// it needs for that, and nothing is sent or downloaded.
class BillReader {
  const BillReader();

  Future<List<ScannedLine>> read(String path) async {
    final recognizer = TextRecognizer();
    try {
      final text = await recognizer.processImage(InputImage.fromFilePath(path));
      return straighten([
        for (final block in text.blocks)
          for (final line in block.lines) (line.text, line.cornerPoints),
      ]);
    } finally {
      await recognizer.close();
    }
  }
}

/// Turns the page upright, so that what is beside a label on paper is also
/// beside it here. The corners of each line go around from its first letter.
List<ScannedLine> straighten(List<(String, List<Point<int>>)> lines) {
  final whole = [
    for (final line in lines)
      if (line.$2.length == 4) line,
  ];
  // The way most of the text runs. Long lines say more about it than short ones.
  var (x, y) = (0, 0);
  for (final (_, corners) in whole) {
    x += corners[1].x - corners[0].x;
    y += corners[1].y - corners[0].y;
  }
  final angle = atan2(y, x);
  Point<double> turn(Point<int> p) => Point(
    p.x * cos(angle) + p.y * sin(angle),
    p.y * cos(angle) - p.x * sin(angle),
  );
  return [
    for (final (text, corners) in whole)
      if (corners.map(turn).toList() case final turned)
        ScannedLine(
          text,
          Rect.fromLTRB(
            turned.map((p) => p.x).reduce(min),
            turned.map((p) => p.y).reduce(min),
            turned.map((p) => p.x).reduce(max),
            turned.map((p) => p.y).reduce(max),
          ),
        ),
  ];
}
