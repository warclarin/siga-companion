import 'dart:ui';

import 'package:siga_companion/features/scan/bill_parser.dart';

/// Turns a drawing of a bill into what the phone would read from a photo. Two
/// spaces or more start a new piece of text, in the same row.
///
/// Every layout in these tests is invented. None is copied from a real bill.
List<ScannedLine> layout(String drawing) => [
  for (final (row, text) in drawing.split('\n').indexed)
    for (final piece in RegExp(r'\S+(?: \S+)*').allMatches(text))
      ScannedLine(
        piece[0]!,
        Rect.fromLTRB(
          piece.start * 10,
          row * 30,
          piece.end * 10,
          row * 30 + 20,
        ),
      ),
];
