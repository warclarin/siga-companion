import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:siga_companion/features/scan/bill_parser.dart';
import 'package:siga_companion/features/scan/bill_reader.dart';

import 'layout.dart';

/// The corners of [line] on a photo that was turned by [degrees].
(String, List<Point<int>>) _turned(ScannedLine line, double degrees) {
  final angle = degrees * pi / 180;
  final box = line.box;
  return (
    line.text,
    [
      for (final p in [
        box.topLeft,
        box.topRight,
        box.bottomRight,
        box.bottomLeft,
      ])
        Point(
          (p.dx * cos(angle) - p.dy * sin(angle)).round(),
          (p.dx * sin(angle) + p.dy * cos(angle)).round(),
        ),
    ],
  );
}

void main() {
  // An invented layout.
  final page = layout('''
PENALTY                                        115.54
TOTAL AMOUNT DUE                               2,310.80
SERVICE FEE                                    25.00''');

  for (final degrees in [0.0, 4.0, -6.0, 90.0, 180.0, -90.0]) {
    test('a page turned by $degrees degrees reads the same', () {
      final lines = straighten([for (final l in page) _turned(l, degrees)]);
      expect(parseBill(lines, today: DateTime(2026, 12)).amount, 2310.8);
    });
  }

  test('no text, or a line without a place, is no error', () {
    expect(straighten([]), isEmpty);
    expect(straighten([('AMOUNT DUE', [])]), isEmpty);
  });
}
