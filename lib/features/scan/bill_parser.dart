import 'dart:math';
import 'dart:ui' show Rect;

import '../bills/number_input.dart';

/// A line of text on a photo, and where it is.
class ScannedLine {
  const ScannedLine(this.text, this.box);

  final String text;
  final Rect box;
}

/// What could be read from a photo of a bill. Null for what was not clear.
class BillScan {
  const BillScan({this.month, this.amount, this.dueDate, this.kwh});

  /// The first day of the billing month.
  final DateTime? month;
  final double? amount;
  final DateTime? dueDate;
  final double? kwh;

  bool get isEmpty =>
      month == null && amount == null && dueDate == null && kwh == null;
}

/// Finds the details of a bill in the [lines] of a photo.
///
/// A wrong amount is worse than none, so a value only counts next to a label
/// that says exactly what it is. Anything that could mean two things is left
/// out.
BillScan parseBill(List<ScannedLine> lines, {required DateTime today}) {
  final page = _Page([
    for (final line in lines)
      if (!_decoration.hasMatch(line.text)) line,
  ]);
  bool isRecent(DateTime date) =>
      date.year >= today.year - 10 && date.year <= today.year + 1;
  DateTime? recent(DateTime? date) =>
      date != null && isRecent(date) ? date : null;

  final month = page.find(_monthLabel, (text) => recent(readMonth(text)));
  final dueDate = page.find(_dueDateLabel, (text) => recent(readDate(text)));
  // One of the two was misread, and there is no telling which.
  final together =
      month == null ||
      dueDate == null ||
      !dueDate.isBefore(month) &&
          dueDate.isBefore(DateTime(month.year, month.month + 4));
  return BillScan(
    month: together ? month : null,
    amount: page.find(_amountLabel, readAmount),
    dueDate: together ? dueDate : null,
    kwh: page.find(_kwhLabel, readKwh),
  );
}

// Each label has to start its line. What follows must be the value or nothing,
// so "Amount due after due date" is not an "Amount due".

final _amountLabel = _label(r'(?:TOTAL\s+)?AMOUNT\s+(?:DUE|PAYABLE)');
final _dueDateLabel = _label(r'(?:PAYMENT\s+)?DUE\s+DATE');
final _kwhLabel = _label(
  r'(?:TOTAL\s+)?(?:KWH\s+(?:USED|CONSUMED|CONSUMPTION)'
  r'|CONSUMPTION\s+\(?KWH\)?(?!\w))',
);
final _monthLabel = _label(r'BILL(?:ING)?\s+(?:MONTH|PERIOD)');

RegExp _label(String words) => RegExp(
  '^\\s*(?:$words)(?![A-Z0-9])(?:[\\s:]|\\.{2,})*',
  caseSensitive: false,
);

/// Words that turn a label or a column into something else, such as the amount
/// to pay when late.
final _misleading = RegExp(
  r'\b(?:AFTER|LATE|PENALT(?:Y|IES)|SURCHARGES?|INTEREST|PREV|PREVIOUS|PAST'
  r'|LAST|OVERDUE|UNPAID|ARREARS|BALANCE|DEPOSIT|CREDIT|ADJUSTMENTS?|ADVANCE'
  r'|DISCONNECT(?:ION|ED)?|RECONNECTION|AVERAGE|AVE|AVG|DAILY|ESTIMATED?'
  r'|MINIMUM|NEXT|WITHOUT|EXCLUDING)\b',
  caseSensitive: false,
);

/// A peso sign or colon that was read as a line of its own.
final _decoration = RegExp(
  r'^\s*(?:₱|P|PHP|\(PHP\)|:|\.+)?\s*$',
  caseSensitive: false,
);

final _currency = RegExp(r'^\(?(?:PHP\.?|₱|P)\)?[\s:]*', caseSensitive: false);

final _letter = RegExp('[A-Za-z]');
final _digit = RegExp('[0-9]');

/// The lines of a photo, and what is next to what.
class _Page {
  _Page(this.lines);

  final List<ScannedLine> lines;

  /// The value that [read] finds at every [label] on the page. Null unless
  /// they all agree.
  T? find<T extends Object>(RegExp label, T? Function(String text) read) {
    final found = <T>{};
    for (final line in lines) {
      final text = _fixLabel(line.text);
      final match = label.firstMatch(text);
      if (match == null) continue;
      final rest = text.substring(match.end);
      if (_valueAt(line, rest, read) case final value?) found.add(value);
    }
    return found.length == 1 ? found.single : null;
  }

  T? _valueAt<T extends Object>(
    ScannedLine label,
    String rest,
    T? Function(String text) read,
  ) {
    final after = rest.replaceFirst(_currency, '').trim();
    final right = _rightOf(label);
    final values = {for (final line in right) ?read(line.text)};
    if (after.isNotEmpty) {
      final value = read(after);
      // Another value in the row: one of them is for paying late, maybe.
      if (value == null || values.any((other) => other != value)) return null;
      return _isPartOfAnother(label, label) ? null : value;
    }

    ScannedLine? source;
    T? value;
    if (values.length > 1) return null;
    if (right.isNotEmpty && _sameRow(label.box, right.first.box)) {
      value = read(right.first.text);
      if (value != null) source = right.first;
    }
    final below = _below(label);
    if (below.length == 1 && !_hasOwnLabel(below.single, label)) {
      final lower = read(below.single.text);
      if (value != null && lower != null && lower != value) return null;
      if (value == null && lower != null) {
        // A value to the right that was not in line after all.
        if (values.any((other) => other != lower)) return null;
        value = lower;
        source = below.single;
      }
    }
    if (source == null || _isPartOfAnother(label, source)) return null;
    return _isUnderMisleading(source, label) ? null : value;
  }

  /// What is to the right of [line], nearest first. Loose, so that a crooked
  /// photo counts as doubt.
  List<ScannedLine> _rightOf(ScannedLine line) => [
    for (final other in lines)
      if (other != line &&
          other.box.left > line.box.center.dx &&
          other.box.center.dx > line.box.right &&
          _overlap(
                line.box.top,
                line.box.bottom,
                other.box.top,
                other.box.bottom,
              ) >
              0.2)
        other,
  ]..sort((a, b) => a.box.left.compareTo(b.box.left));

  /// The closest row right under [line], where it is in the same column.
  List<ScannedLine> _below(ScannedLine line) {
    final under = [
      for (final other in lines)
        if (other != line &&
            other.box.center.dy > line.box.bottom &&
            other.box.top - line.box.bottom < line.box.height * 1.5 &&
            _sameColumn(line.box, other.box))
          other,
    ]..sort((a, b) => a.box.top.compareTo(b.box.top));
    if (under.isEmpty) return under;
    return [
      for (final other in under)
        if (other.box.top < under.first.box.center.dy) other,
    ];
  }

  ScannedLine? _above(ScannedLine line) {
    ScannedLine? nearest;
    for (final other in lines) {
      if (other != line &&
          other.box.center.dy < line.box.top &&
          _sameColumn(line.box, other.box) &&
          (nearest == null || other.box.bottom > nearest.box.bottom)) {
        nearest = other;
      }
    }
    return nearest;
  }

  /// Whether [value], found under [label], is next to words of its own.
  bool _hasOwnLabel(ScannedLine value, ScannedLine label) {
    ScannedLine? nearest;
    for (final other in lines) {
      if (other != value &&
          other != label &&
          other.box.center.dx < value.box.left &&
          _sameRow(other.box, value.box) &&
          (nearest == null || other.box.right > nearest.box.right)) {
        nearest = other;
      }
    }
    return nearest != null &&
        _letter.hasMatch(nearest.text) &&
        !_digit.hasMatch(nearest.text);
  }

  /// Whether [label] goes on in the line above or below it, such as
  /// "Amount due" over "after due date". [source] has its value.
  bool _isPartOfAnother(ScannedLine label, ScannedLine source) {
    final below = _below(label);
    final above = _above(label);
    return [
      ...below,
      if (above != null &&
          label.box.top - above.box.bottom < label.box.height * 1.5)
        above,
    ].any(
      (line) =>
          line != source &&
          _misleading.hasMatch(line.text) &&
          !_hasOwnValue(line, source),
    );
  }

  /// Whether the column of [value] is headed by something misleading.
  bool _isUnderMisleading(ScannedLine value, ScannedLine label) {
    var line = _above(value);
    while (line != null && line != label) {
      if (_misleading.hasMatch(line.text)) return !_hasOwnValue(line, value);
      // Other values of the same column.
      if (_letter.hasMatch(line.text) && !_digit.hasMatch(line.text)) {
        return false;
      }
      line = _above(line);
    }
    return false;
  }

  /// Whether [line] is a row of its own, with a value other than [taken].
  bool _hasOwnValue(ScannedLine line, ScannedLine taken) =>
      _digit.hasMatch(line.text) ||
      _rightOf(line).any(
        (other) =>
            other != taken &&
            _sameRow(line.box, other.box) &&
            _digit.hasMatch(other.text),
      );
}

bool _sameRow(Rect a, Rect b) =>
    _overlap(a.top, a.bottom, b.top, b.bottom) > 0.5;

bool _sameColumn(Rect a, Rect b) =>
    _overlap(a.left, a.right, b.left, b.right) > 0.3;

/// How much of the shorter of two stretches is inside the other, up to 1.
double _overlap(double startA, double endA, double startB, double endB) {
  final shorter = min(endA - startA, endB - startB);
  if (shorter <= 0) return 0;
  return (min(endA, endB) - max(startA, startB)) / shorter;
}

/// "AM0UNT" -> "AMOUNT". Only inside a word, so numbers stay as they are.
String _fixLabel(String text) =>
    text.replaceAll(RegExp('(?<=[A-Za-z])0(?=[A-Za-z])'), 'O');

/// Letters that look like digits, where only a digit makes sense. Null if it
/// has as many letters as digits, so a word never becomes a number.
String? _digits(String text) {
  final letters = RegExp('[OoIl|]').allMatches(text).length;
  if (letters > 0 && _digit.allMatches(text).length <= letters) {
    // "1O" and "O4" are common enough in dates.
    if (letters > 1 || !_digit.hasMatch(text)) return null;
  }
  return text.replaceAll(RegExp('[Oo]'), '0').replaceAll(RegExp('[Il|]'), '1');
}

final _amount = RegExp(r'^(?:\d{1,3}(?:,\d{3})+|\d+)\.\d{2}$');
final _usage = RegExp(r'^(?:\d{1,3}(?:,\d{3})+|\d+)(?:\.\d{1,2})?$');

/// "P 2,31O.80" -> 2310.8. The centavos have to be there: without them it could
/// be any number on the bill.
double? readAmount(String text) =>
    _number(text.trim().replaceFirst(_currency, ''), _amount);

/// "171 kWh" -> 171.
double? readKwh(String text) => _number(
  text.replaceFirst(RegExp(r'\s*K\s?W\s?H\.?\s*$', caseSensitive: false), ''),
  _usage,
);

double? _number(String text, RegExp shape) {
  // "2, 310.80" is one number, "2 310.80" could be two.
  final joined = text.trim().replaceAll(RegExp(r'\s*,\s*'), ',');
  final digits = _digits(joined);
  if (digits == null || !shape.hasMatch(digits)) return null;
  final number = parseNumber(digits);
  return number == null || number == 0 ? null : number;
}

const _months = [
  'JAN(?:UARY)?', 'FEB(?:RUARY)?', 'MAR(?:CH)?', 'APR(?:IL)?', 'MAY', //
  'JUNE?', 'JULY?', 'AUG(?:UST)?', 'SEPT?(?:EMBER)?', 'OCT(?:OBER)?',
  'NOV(?:EMBER)?', 'DEC(?:EMBER)?',
];
final _monthName = '(${_months.join('|')})';
const _n = '[0-9OoIl|]';
const _gap = r'[\s.,/-]+';
const _maybeGap = r'[\s.,/-]*';

RegExp _date(String pattern) => RegExp('^$pattern\$', caseSensitive: false);

final _nameFirst = _date('$_monthName$_maybeGap($_n{1,2})$_gap($_n{4})');
final _dayFirst = _date('($_n{1,2})$_maybeGap$_monthName$_maybeGap($_n{4})');
final _numbers = _date(
  '($_n{1,2})\\s*([/-])\\s*($_n{1,2})\\s*\\2\\s*($_n{4}|$_n{2})',
);
final _yearFirst = _date('($_n{4})-($_n{2})-($_n{2})');
final _nameAndYear = _date('$_monthName$_maybeGap($_n{4})');
final _numberAndYear = _date('($_n{1,2})\\s*[/-]\\s*($_n{4})');

/// Reads "Jan 4, 2027", "4 January 2027" and "01/04/2027", where the month comes
/// first, as on bills in the Philippines.
DateTime? readDate(String text) {
  final date = text.trim();
  if (_nameFirst.firstMatch(date) case final m?) {
    return _day(_int(m[3]!), _monthNumber(m[1]!), _int(m[2]!));
  }
  if (_dayFirst.firstMatch(date) case final m?) {
    return _day(_int(m[3]!), _monthNumber(m[2]!), _int(m[1]!));
  }
  if (_yearFirst.firstMatch(date) case final m?) {
    return _day(_int(m[1]!), _int(m[2]!), _int(m[3]!));
  }
  if (_numbers.firstMatch(date) case final m?) {
    final year = _int(m[4]!);
    return _day(
      year != null && m[4]!.length == 2 ? 2000 + year : year,
      _int(m[1]!),
      _int(m[3]!),
    );
  }
  return null;
}

/// Reads "December 2026", "12/2026", or a period within one month. A period
/// across two months does not say which of them the bill is for.
DateTime? readMonth(String text) {
  final month = text.trim();
  if (_nameAndYear.firstMatch(month) case final m?) {
    return _day(_int(m[2]!), _monthNumber(m[1]!), 1);
  }
  if (_numberAndYear.firstMatch(month) case final m?) {
    return _day(_int(m[2]!), _int(m[1]!), 1);
  }
  final ends = month.split(RegExp(r'\s+(?:-|–|—|TO)\s+', caseSensitive: false));
  if (ends.length != 2) return null;
  final (start, end) = (readDate(ends[0]), readDate(ends[1]));
  if (start == null || end == null || end.isBefore(start)) return null;
  return start.year == end.year && start.month == end.month
      ? DateTime(start.year, start.month)
      : null;
}

int? _int(String text) => int.tryParse(_digits(text) ?? '');

int _monthNumber(String name) =>
    _months.indexWhere(
      (month) => RegExp('^$month\$', caseSensitive: false).hasMatch(name),
    ) +
    1;

/// Null for a day that does not exist, such as February 30.
DateTime? _day(int? year, int? month, int? day) {
  if (year == null || month == null || day == null) return null;
  final date = DateTime(year, month, day);
  return date.month == month && date.day == day ? date : null;
}
