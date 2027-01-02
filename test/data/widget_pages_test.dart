import 'package:flutter_test/flutter_test.dart';
import 'package:siga_companion/data/models/bill.dart';
import 'package:siga_companion/data/models/saved_account.dart';
import 'package:siga_companion/data/widget_pages.dart';

import '../helpers.dart';

const _rental = SavedAccount(id: 'rental', nickname: 'Rental');
const _store = SavedAccount(id: 'store', nickname: 'Store');
const _accounts = [home, _rental, _store];

Bill _due(String account, DateTime? date, {double amount = 100}) => bill(
  '$account $date',
  accountId: account,
  period: DateTime(2026, 12),
  amount: amount,
  dueDate: date,
);

/// Picks a page as BillsWidget.kt does.
WidgetPage _on(DateTime day, List<Bill> bills) => widgetPages(
  _accounts,
  bills,
).lastWhere((page) => page.from == null || !page.from!.isAfter(day));

void main() {
  final today = DateTime(2026, 12, 25);
  final paid = bill(
    'paid',
    period: DateTime(2026, 11),
    dueDate: DateTime(2026, 11, 20),
    paid: true,
  );

  test('no bills yet, also when only deleted accounts had some', () {
    for (final bills in [
      <Bill>[],
      [_due('gone', today)],
    ]) {
      final page = widgetPages(_accounts, bills).single;
      expect(page.headline, 'No bills yet');
      expect((page.label, page.overdue), ('', ''));
    }
    expect(widgetPages(const [], const []).single.headline, 'No bills yet');
  });

  test('all paid up, whatever a deleted account owes', () {
    final page = widgetPages(_accounts, [paid, _due('gone', today)]).single;
    expect(page.headline, 'All paid up');
    expect((page.label, page.overdue), ('', ''));
  });

  test('unreadable bills have no amount', () {
    final page = unreadablePages.single;
    expect(page.headline, 'Open the app');
    expect('$page', isNot(contains('₱')));
  });

  test('moves on by itself as days pass', () {
    final bills = [
      _due('home', DateTime(2026, 12, 31), amount: 1000.5),
      _due('rental', DateTime(2027, 1, 4), amount: 200),
      paid,
    ];
    // Nothing else changes the texts.
    expect(
      [for (final page in widgetPages(_accounts, bills)) page.from],
      [null, DateTime(2027), DateTime(2027, 1, 5)],
    );
    for (final (day, overdue, detail) in [
      (today, '', 'Due Dec 31: Home'),
      // Due today is not overdue.
      (DateTime(2026, 12, 31), '', 'Due Dec 31: Home'),
      (DateTime(2027), '1 bill overdue', 'Due Jan 4: Rental'),
      (DateTime(2027, 1, 4), '1 bill overdue', 'Due Jan 4: Rental'),
      (DateTime(2027, 1, 5), '2 bills overdue', ''),
      (DateTime(2028), '2 bills overdue', ''),
    ]) {
      final page = _on(day, bills);
      expect((page.overdue, page.detail), (overdue, detail), reason: '$day');
      expect((page.label, page.headline), ('Total unpaid', '₱1,200.50'));
    }
  });

  test('accounts due on one date are named together', () {
    final two = [_due('rental', today), _due('home', today)];
    expect(_on(today, two).detail, 'Due Dec 25: Home and Rental');
    expect(widgetPages(_accounts, two), hasLength(2));
    final three = [...two, _due('store', today)];
    expect(_on(today, three).detail, 'Due Dec 25: 3 accounts');
  });

  test('a bill without a due date counts, but is never overdue', () {
    final undated = _due('home', null);
    final page = widgetPages(_accounts, [undated]).single;
    expect((page.headline, page.overdue), ('₱100.00', ''));
    expect(page.detail, '1 bill, no due date');

    final late = _on(DateTime(2027), [undated, _due('rental', today)]);
    expect(late.headline, '₱200.00');
    expect((late.overdue, late.detail), ('1 bill overdue', ''));
  });

  test('never shows an account number', () {
    for (final page in widgetPages(_accounts, [_due('home', today)])) {
      expect('$page', isNot(contains(home.accountNumber)));
    }
  });
}
