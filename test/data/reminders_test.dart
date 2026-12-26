import 'package:flutter_test/flutter_test.dart';
import 'package:siga_companion/data/models/bill.dart';
import 'package:siga_companion/data/models/saved_account.dart';
import 'package:siga_companion/data/reminders.dart';

import '../helpers.dart';

const _rental = SavedAccount(id: 'rental', nickname: 'Rental');
const _store = SavedAccount(id: 'store', nickname: 'Store');
const _all = ReminderSettings(
  dueDates: true,
  readingDay: true,
  missingBill: true,
);

SavedAccount _readOn(int day, {String id = 'home', String name = 'Home'}) =>
    SavedAccount(id: id, nickname: name, readingDay: day);

/// "2026-12-28 09:00 | title | body" for each reminder.
List<String> _plan({
  List<SavedAccount> accounts = const [home],
  List<Bill> bills = const [],
  ReminderSettings settings = _all,
  required DateTime now,
}) => [
  for (final r in remindersFor(
    accounts: accounts,
    bills: bills,
    settings: settings,
    now: now,
  ))
    '${r.time.toString().substring(0, 16)} | ${r.title} | ${r.body}',
];

void main() {
  final dec = DateTime(2026, 12);

  group('due dates', () {
    const settings = ReminderSettings(dueDates: true);
    final due = bill(
      '1',
      period: dec,
      amount: 2184.35,
      dueDate: DateTime(2027, 1, 4),
    );

    test('three days before and on the day, at nine', () {
      expect(_plan(bills: [due], settings: settings, now: testNow), [
        '2027-01-01 09:00 | Home bill due in 3 days | ₱2,184.35, due Jan 4',
        '2027-01-04 09:00 | Home bill due today | ₱2,184.35, due Jan 4',
      ]);
    });

    test('leaves out times that have passed', () {
      expect(
        _plan(bills: [due], settings: settings, now: DateTime(2027, 1, 1, 9)),
        ['2027-01-04 09:00 | Home bill due today | ₱2,184.35, due Jan 4'],
      );
      expect(
        _plan(bills: [due], settings: settings, now: DateTime(2027, 1, 4, 10)),
        isEmpty,
      );
    });

    test('nothing for a paid bill, or one without a due date', () {
      final bills = [
        bill('1', period: dec, dueDate: DateTime(2027, 1, 4), paid: true),
        bill('2', period: DateTime(2026, 11)),
      ];
      expect(_plan(bills: bills, settings: settings, now: testNow), isEmpty);
    });

    test('nothing for a bill whose account is gone', () {
      expect(
        _plan(
          accounts: [_rental],
          bills: [due],
          settings: settings,
          now: testNow,
        ),
        isEmpty,
      );
    });
  });

  group('reading day', () {
    const settings = ReminderSettings(readingDay: true);

    test('this month and the next two', () {
      expect(_plan(accounts: [_readOn(29)], settings: settings, now: testNow), [
        '2026-12-29 09:00 | Today is reading day for Home | Add the bill when it arrives.',
        '2027-01-29 09:00 | Today is reading day for Home | Add the bill when it arrives.',
        // 2027 has no February 29.
        '2027-02-28 09:00 | Today is reading day for Home | Add the bill when it arrives.',
      ]);
    });

    test('uses the last day of every shorter month', () {
      List<String> days(DateTime now) => [
        for (final r in _plan(
          accounts: [_readOn(31)],
          settings: settings,
          now: now,
        ))
          r.substring(0, 10),
      ];
      expect(days(DateTime(2027, 2)), [
        '2027-02-28',
        '2027-03-31',
        '2027-04-30',
      ]);
      expect(days(DateTime(2028, 2)), [
        '2028-02-29',
        '2028-03-31',
        '2028-04-30',
      ]);
    });

    test('skips a month that already has its bill', () {
      final plan = _plan(
        accounts: [_readOn(29)],
        bills: [bill('1', period: dec)],
        settings: settings,
        now: testNow,
      );
      expect(plan, hasLength(2));
      expect(plan.first, startsWith('2027-01-29'));
    });

    test('nothing for an account without one', () {
      expect(_plan(settings: settings, now: testNow), isEmpty);
    });
  });

  group('missing bill', () {
    const settings = ReminderSettings(missingBill: true);

    test('on the last day of this month and the next two', () {
      expect(_plan(settings: settings, now: testNow), [
        '2026-12-31 09:00 | Add your Dec bill | No bill yet for Home',
        '2027-01-31 09:00 | Add your Jan bill | No bill yet for Home',
        '2027-02-28 09:00 | Add your Feb bill | No bill yet for Home',
      ]);
    });

    test('names only the accounts without a bill for the month', () {
      final plan = _plan(
        accounts: [home, _rental, _store],
        bills: [bill('1', period: dec)],
        settings: settings,
        now: testNow,
      );
      expect(plan[0], endsWith('No bill yet for Rental and Store'));
      expect(plan[1], endsWith('No bill yet for Home, Rental and Store'));
    });

    test('nothing for a month in which every account has its bill', () {
      final plan = _plan(
        bills: [bill('1', period: dec)],
        settings: settings,
        now: testNow,
      );
      expect(plan.first, startsWith('2027-01-31'));
    });

    test('an account read that same day gets only the reading reminder', () {
      final plan = _plan(accounts: [_readOn(31)], now: testNow);
      expect(plan.first, contains('Today is reading day for Home'));
      expect(plan.first, isNot(contains('No Dec bill')));
    });
  });

  test('everything for one day is one reminder', () {
    final plan = _plan(
      accounts: [
        home,
        _readOn(31, id: 'rental', name: 'Rental'),
        _store,
      ],
      bills: [
        bill(
          '1',
          period: DateTime(2026, 11),
          amount: 100,
          dueDate: DateTime(2026, 12, 31),
        ),
        bill(
          '2',
          accountId: 'store',
          period: DateTime(2026, 11),
          amount: 250,
          dueDate: DateTime(2027, 1, 3),
        ),
      ],
      now: testNow,
    );
    expect(
      plan[1],
      '2026-12-31 09:00 | 4 bill reminders | '
      'Home bill due today: ₱100.00\n'
      'Store bill due in 3 days: ₱250.00\n'
      'Today is reading day for Rental\n'
      'No Dec bill yet for Home and Store',
    );
  });

  test('nothing when everything is off, or without accounts', () {
    final bills = [bill('1', period: dec, dueDate: DateTime(2027, 1, 4))];
    expect(
      _plan(
        accounts: [_readOn(29)],
        bills: bills,
        settings: const ReminderSettings(),
        now: testNow,
      ),
      isEmpty,
    );
    expect(_plan(accounts: [], bills: bills, now: testNow), isEmpty);
  });

  group('the note on Home', () {
    String? note(
      DateTime today, {
      List<SavedAccount> accounts = const [home],
      List<Bill>? bills,
      DateTime? hidden,
    }) {
      final missing = missingBillsOn(
        today,
        accounts: accounts,
        bills: bills ?? [bill('1', period: DateTime(2026, 11))],
        hiddenMonth: hidden,
      );
      return missing == null
          ? null
          : '${missing.month.month}: '
                '${missing.accounts.map((a) => a.nickname).join(', ')}';
    }

    test('runs from the 23rd to the 7th of the next month', () {
      expect(note(DateTime(2026, 12, 22)), isNull);
      expect(note(DateTime(2026, 12, 23)), '12: Home');
      expect(note(DateTime(2026, 12, 31)), '12: Home');
      expect(note(DateTime(2027, 1, 7)), '12: Home');
      expect(note(DateTime(2027, 1, 8)), isNull);
    });

    test('starts on the reading day if there is one', () {
      expect(note(DateTime(2026, 12, 14), accounts: [_readOn(15)]), isNull);
      expect(note(DateTime(2026, 12, 15), accounts: [_readOn(15)]), '12: Home');
      expect(note(DateTime(2026, 12, 28), accounts: [_readOn(29)]), isNull);
      expect(note(DateTime(2027, 2, 28), accounts: [_readOn(31)]), '2: Home');
    });

    test('goes away once the bill is added', () {
      expect(
        note(DateTime(2026, 12, 25), bills: [bill('1', period: dec)]),
        isNull,
      );
    });

    test('names only the accounts that are missing one', () {
      expect(
        note(
          DateTime(2026, 12, 25),
          accounts: [
            home,
            _readOn(20, id: 'r', name: 'Rental'),
            _readOn(29, id: 's', name: 'Store'),
          ],
          bills: [bill('1', period: dec)],
        ),
        '12: Rental',
      );
    });

    test('leaves a new account alone until it has a bill or a reading day', () {
      expect(note(DateTime(2026, 12, 25), bills: []), isNull);
      expect(
        note(DateTime(2026, 12, 25), accounts: [_readOn(23)], bills: []),
        '12: Home',
      );
      // It may not have existed last month.
      expect(
        note(DateTime(2027, 1, 2), accounts: [_readOn(23)], bills: []),
        isNull,
      );
    });

    test('last month comes before an early reading day', () {
      final accounts = [_readOn(5)];
      expect(note(DateTime(2027, 1, 6), accounts: accounts), '12: Home');
      expect(note(DateTime(2027, 1, 8), accounts: accounts), '1: Home');
    });

    test('hiding a month also hides the ones before it', () {
      expect(note(DateTime(2026, 12, 25), hidden: dec), isNull);
      expect(note(DateTime(2027, 1, 2), hidden: dec), isNull);
      expect(note(DateTime(2027, 1, 25), hidden: dec), '1: Home');
      final early = [_readOn(5)];
      expect(
        note(DateTime(2027, 1, 6), accounts: early, hidden: dec),
        '1: Home',
      );
      expect(
        note(DateTime(2027, 1, 6), accounts: early, hidden: DateTime(2027)),
        isNull,
      );
    });
  });
}
