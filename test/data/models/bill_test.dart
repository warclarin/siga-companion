import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:siga_companion/data/models/bill.dart';

Bill _bill({
  DateTime? period,
  DateTime? dueDate,
  double? kwh,
  bool paid = false,
  DateTime? paidDate,
  String reference = '',
  String receipt = '',
  String note = '',
}) => Bill(
  id: 'b1',
  accountId: 'a1',
  period: period ?? DateTime(2026, 12),
  amount: 2184.35,
  dueDate: dueDate,
  kwh: kwh,
  paid: paid,
  paidDate: paidDate,
  reference: reference,
  receipt: receipt,
  note: note,
);

Bill _roundTrip(Bill bill) => Bill.fromJson(
  jsonDecode(jsonEncode(bill.toJson())) as Map<String, dynamic>,
);

void main() {
  test('the period is kept as a month and labelled', () {
    final bill = _bill(period: DateTime(2026, 12, 25, 14));
    expect(bill.period, DateTime(2026, 12));
    expect(bill.toJson()['period'], '2026-12');
    expect(_roundTrip(bill).period, DateTime(2026, 12));
    expect(bill.periodLabel, 'Dec 2026');
  });

  test('a full bill survives storage', () {
    final bill = _roundTrip(
      _bill(
        dueDate: DateTime(2027, 1, 4),
        kwh: 176.5,
        paid: true,
        paidDate: DateTime(2026, 12, 28),
        reference: '9021 AB7',
        receipt: 'a1.jpg',
        note: 'Paid in cash',
      ),
    );
    expect(bill.id, 'b1');
    expect(bill.accountId, 'a1');
    expect(bill.amount, 2184.35);
    expect(bill.dueDate, DateTime(2027, 1, 4));
    expect(bill.kwh, 176.5);
    expect(bill.paid, isTrue);
    expect(bill.paidDate, DateTime(2026, 12, 28));
    expect(bill.reference, '9021 AB7');
    expect(bill.receipt, 'a1.jpg');
    expect(bill.note, 'Paid in cash');
  });

  test('missing optional details stay missing', () {
    final bill = _roundTrip(_bill());
    expect(bill.dueDate, isNull);
    expect(bill.kwh, isNull);
    expect(bill.paid, isFalse);
    expect(bill.paidDate, isNull);
    expect(bill.reference, '');
    expect(bill.note, '');
  });

  test('a bill saved before there were references and receipts loads', () {
    final json = _bill(paid: true).toJson()
      ..remove('reference')
      ..remove('receipt');
    expect(Bill.fromJson(json).reference, '');
    expect(Bill.fromJson(json).receipt, '');
  });

  test('the receipt stays through every change but its own', () {
    final bill = _bill(receipt: 'a1.jpg');
    final paid = bill.markPaid(DateTime(2026, 12, 25));
    expect(paid.receipt, 'a1.jpg');
    expect(paid.markUnpaid().receipt, 'a1.jpg');
    expect(paid.withReference('X').receipt, 'a1.jpg');
    expect(paid.withReceipt('').toJson(), {...paid.toJson(), 'receipt': ''});
  });

  test('an unreadable due date is dropped instead of failing', () {
    final json = _bill().toJson()..['dueDate'] = 'soon';
    expect(Bill.fromJson(json).dueDate, isNull);
  });

  test('a bill without an amount or month is refused, not guessed', () {
    for (final key in ['amount', 'period', 'id', 'accountId']) {
      final json = _bill().toJson()..remove(key);
      expect(() => Bill.fromJson(json), throwsFormatException, reason: key);
    }
  });

  test('a bill is overdue only from the day after its due date', () {
    final bill = _bill(dueDate: DateTime(2026, 12, 3));
    expect(isOverdue(bill, DateTime(2026, 12, 3, 23, 59)), isFalse);
    expect(isOverdue(bill, DateTime(2026, 12, 4)), isTrue);
  });

  test('paid bills and bills with no due date are never overdue', () {
    final now = DateTime(2030);
    expect(
      isOverdue(_bill(paid: true, dueDate: DateTime(2026, 12, 3)), now),
      isFalse,
    );
    expect(isOverdue(_bill(), now), isFalse);
  });

  test('marking as paid sets the date and undoing it clears the date', () {
    final paid = _bill(note: 'x', kwh: 9).markPaid(DateTime(2026, 12, 25, 9));
    expect(paid.paid, isTrue);
    expect(paid.paidDate, DateTime(2026, 12, 25));
    expect((paid.note, paid.kwh), ('x', 9));

    final unpaid = paid.markUnpaid();
    expect(unpaid.paid, isFalse);
    expect(unpaid.paidDate, isNull);
  });

  test('the reference stays through marking as unpaid by mistake', () {
    final paid = _bill(reference: 'AB12').markPaid(DateTime(2026, 12, 25));
    expect(paid.reference, 'AB12');
    expect(paid.markUnpaid().reference, 'AB12');
    final changed = paid.withReference('CD34');
    expect(changed.toJson(), {...paid.toJson(), 'reference': 'CD34'});
  });

  test('the cost per kWh needs some usage', () {
    expect(_bill(kwh: 200).costPerKwh, closeTo(10.92, 0.01));
    expect(_bill(kwh: 0).costPerKwh, isNull);
    expect(_bill().costPerKwh, isNull);
  });
}
