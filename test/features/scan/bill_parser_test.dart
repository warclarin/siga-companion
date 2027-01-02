import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:siga_companion/features/scan/bill_parser.dart';

import 'layout.dart';

final _today = DateTime(2026, 12, 28);

/// Month, amount, due date and kWh, in the order of [BillScan].
typedef _Found = (DateTime?, double?, DateTime?, double?);

_Found _parse(String drawing) => _found(layout(drawing));

_Found _found(List<ScannedLine> lines) {
  final scan = parseBill(lines, today: _today);
  return (scan.month, scan.amount, scan.dueDate, scan.kwh);
}

final _december = DateTime(2026, 12);
final _jan4 = DateTime(2027, 1, 4);

// Every bill here is invented. None of them is a real NONECO layout.
void main() {
  final readable = <String, (String, _Found)>{
    'labels and values on one line': (
      '''
INVENTED ELECTRIC COMPANY
Bill Month: December 2026
kWh Used: 171
Due Date: Jan 4, 2027
TOTAL AMOUNT DUE: P 2,310.80''',
      (_december, 2310.8, _jan4, 171),
    ),
    'values in a column to the right': (
      '''
BILLING MONTH           DEC 2026
ACCOUNT NO.             1000-0000-01
KWH CONSUMED            1,171.5
DUE DATE                01/04/2027
TOTAL AMOUNT DUE        ₱2,310.80''',
      (_december, 2310.8, _jan4, 1171.5),
    ),
    'values under their labels': (
      '''
BILL MONTH     KWH USED     DUE DATE        AMOUNT DUE
12/2026        171          JAN. 04, 2027   2,310.80''',
      (_december, 2310.8, _jan4, 171),
    ),
    'a peso sign and a colon on their own': (
      '''
DUE DATE      :    JANUARY 04 2027
AMOUNT DUE    :    ₱    2,310.80''',
      (null, 2310.8, _jan4, null),
    ),
    'the penalty in a row of its own': (
      '''
TOTAL AMOUNT DUE             2,310.80
AMOUNT AFTER DUE DATE        2,426.34
PENALTY                      115.54''',
      (null, 2310.8, null, null),
    ),
    'the late amount in the row under it': (
      '''
AMOUNT DUE             2,310.80
After due date         2,426.34''',
      (null, 2310.8, null, null),
    ),
    'arrears in the row above': (
      '''
Previous balance       500.00
AMOUNT DUE             2,310.80''',
      (null, 2310.8, null, null),
    ),
    'the same total again on the payment stub': (
      '''
TOTAL AMOUNT DUE       2,310.80
Please bring this part when you pay
AMOUNT DUE             2,310.80''',
      (null, 2310.8, null, null),
    ),
    'a period within one month': (
      'BILLING PERIOD   12/01/2026 - 12/31/2026',
      (_december, null, null, null),
    ),
    'letters read in place of digits': (
      '''
T0TAL AM0UNT DUE       2,3l0.8O
DUE DATE               O1/O4/2O27
KWH USED               l71''',
      (null, 2310.8, _jan4, 171),
    ),
  };
  for (final MapEntry(key: name, value: (drawing, found)) in readable.entries) {
    test('reads $name', () => expect(_parse(drawing), found));
  }

  final misleading = <String, String>{
    'an amount without a label': 'Thank you   2,310.80',
    'the amount after the due date': 'AMOUNT DUE AFTER DUE DATE   2,426.34',
    'the same, on one line': 'AMOUNT DUE AFTER DUE DATE: 2,426.34',
    'a label that goes on below': '''
TOTAL AMOUNT DUE     2,426.34
AFTER DUE DATE''',
    'a label that goes on below, with the amount lower': '''
TOTAL AMOUNT DUE
AFTER DUE DATE
2,426.34''',
    'a label that started above': '''
PREVIOUS
AMOUNT DUE     500.00''',
    'a label that started above its value': '''
PREVIOUS
AMOUNT DUE
500.00''',
    'a due date that is for the penalty': '''
PENALTY AFTER
DUE DATE     01/15/2027''',
    'a column for paying late': '''
                 AFTER DUE DATE
AMOUNT DUE       2,426.34''',
    'two amounts in the row': '''
                BEFORE DUE DATE    AFTER DUE DATE
AMOUNT DUE      2,310.80           2,426.34''',
    'two amounts, one of them with the label': '''
AMOUNT DUE 2,310.80       2,426.34''',
    'two amounts on one line': 'AMOUNT DUE 2,310.80 2,426.34',
    'an amount to the right and another below': '''
AMOUNT DUE     2,310.80
2,426.34''',
    'two totals that differ': '''
AMOUNT DUE             2,000.00
Some charges           310.80
TOTAL AMOUNT DUE       2,310.80''',
    'a value of the label beside it': '''
               AMOUNT DUE
Service fee    25.00''',
    'a value too far down': '''
AMOUNT DUE


2,310.80''',
    'something in between': 'AMOUNT DUE   See back   2,310.80',
    'an amount without centavos': 'AMOUNT DUE   2310',
    'an amount with odd commas': 'AMOUNT DUE   23,10.80',
    'an amount in two pieces': 'AMOUNT DUE   2 310.80',
    'a credit': '''
AMOUNT DUE   -120.00
AMOUNT DUE: -120.00
AMOUNT DUE   (120.00)''',
    'nothing to pay': 'AMOUNT DUE   0.00',
    'a date for an amount': 'AMOUNT DUE   01/04/2027',
    'an average': '''
AVERAGE KWH USED   171
AVERAGE DAILY
KWH USED           6''',
    'a meter reading': '''
PRESENT READING    10171
PREVIOUS READING   10000''',
    'words for a number': '''
KWH USED   Oil
AMOUNT DUE   lO.OO''',
    'another date': '''
BILL DATE           12/26/2026
DISCONNECTION DATE  01/15/2027''',
    'a day that does not exist': 'DUE DATE   02/30/2027',
    'a date with the day first': 'DUE DATE   25/01/2027',
    'a year that is not near': '''
DUE DATE   01/04/2072
DUE DATE   Jan 4, 1027''',
    'a period across two months': '''
BILLING PERIOD   Nov 23, 2026 - Dec 22, 2026''',
    'a due date and month that do not fit together': '''
BILL MONTH   June 2026
DUE DATE     01/04/2027''',
    'a due date before the month': '''
BILL MONTH   December 2026
DUE DATE     01/04/2026''',
    'nothing': '',
  };
  for (final MapEntry(key: name, value: drawing) in misleading.entries) {
    test('leaves out $name', () {
      expect(_parse(drawing), (null, null, null, null));
    });
  }

  test('one unclear detail does not take the others with it', () {
    expect(
      _parse('''
BILLING PERIOD   11/23/2026 - 12/22/2026
DUE DATE         01/04/2027
KWH USED         171
AMOUNT DUE       2,310.80   2,426.34'''),
      (null, null, _jan4, 171.0),
    );
  });

  test('rows that run into each other are doubtful', () {
    const label = ScannedLine('AMOUNT DUE', Rect.fromLTRB(0, 30, 100, 50));
    const upper = ScannedLine('50.00', Rect.fromLTRB(200, 16, 260, 36));
    const lower = ScannedLine('2,310.80', Rect.fromLTRB(200, 43, 280, 63));
    expect(_found([label, upper, lower]), (null, null, null, null));
    // Half a row lower is not beside it.
    expect(_found([label, lower]), (null, null, null, null));
  });

  test('a value in larger print is still beside its label', () {
    expect(
      _found(const [
        ScannedLine('AMOUNT DUE', Rect.fromLTRB(0, 30, 100, 50)),
        ScannedLine('2,310.80', Rect.fromLTRB(200, 15, 400, 65)),
      ]),
      (null, 2310.8, null, null),
    );
  });

  test('the ways to write a date', () {
    for (final text in [
      '01/04/2027', '1/4/2027', '01-04-2027', '01/04/27', '2027-01-04', //
      'Jan 4, 2027', 'JAN. 4,2027', 'JANUARY 04 2027', 'January 4, 2027',
      '04 JAN 2027', '4-Jan-2027', 'Jan-04-2027', ' O1/04/2O27 ',
    ]) {
      expect(readDate(text), _jan4, reason: text);
    }
    for (final text in [
      '', 'Jan 2027', '01/04', '13/04/2027', '00/04/2027', '01/04-2027', //
      'Jan 42027', 'Jan 32, 2027', 'Jam 4, 2027', '01/04/2027 x', '010427',
      '01/04/202',
    ]) {
      expect(readDate(text), isNull, reason: text);
    }
  });

  test('the ways to write a month', () {
    for (final text in [
      'December 2026', 'DEC. 2026', 'Dec-2026', '12/2026', //
      'Dec 1, 2026 to Dec 31, 2026',
    ]) {
      expect(readMonth(text), _december, reason: text);
    }
    for (final text in ['December', '13/2026', '12/26', '2026', 'Dec 2026 x']) {
      expect(readMonth(text), isNull, reason: text);
    }
  });

  test('the ways to write a number', () {
    for (final text in ['2,310.80', '2310.80', 'PHP 2, 310.80', '₱2,31O.80']) {
      expect(readAmount(text), 2310.8, reason: text);
    }
    for (final text in ['2.310.80', '2,310.8', '2,310.80 x', '8 2,310.80']) {
      expect(readAmount(text), isNull, reason: text);
    }
    expect(readKwh('171 kWh'), 171);
    expect(readKwh('1,171.25KWH'), 1171.25);
    for (final text in ['171 kW', '1.171', '17 1', '0', '-5', 'kWh']) {
      expect(readKwh(text), isNull, reason: text);
    }
  });
}
