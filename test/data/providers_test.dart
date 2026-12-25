import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siga_companion/data/models/bill.dart';
import 'package:siga_companion/data/models/saved_account.dart';
import 'package:siga_companion/providers.dart';

const _home = SavedAccount(id: 'home', nickname: 'Home', accountNumber: '1');
const _rental = SavedAccount(id: 'rental', nickname: 'Rental');

Bill _bill(
  String id, {
  String account = 'home',
  int month = 12,
  double amount = 100,
  double? kwh,
  bool paid = false,
  DateTime? dueDate,
}) => Bill(
  id: id,
  accountId: account,
  period: DateTime(2026, month),
  amount: amount,
  kwh: kwh,
  paid: paid,
  dueDate: dueDate,
);

/// A container with both accounts and [bills] saved.
Future<ProviderContainer> _container([List<Bill> bills = const []]) async {
  final container = ProviderContainer.test(
    overrides: [
      clockProvider.overrideWithValue(() => DateTime(2026, 12, 25, 9)),
    ],
  );
  final accounts = container.read(accountsProvider.notifier);
  await accounts.add(_home);
  await accounts.add(_rental);
  for (final bill in bills) {
    await container.read(billsProvider.notifier).upsert(bill);
  }
  return container;
}

List<String> _ids(AsyncValue<List<Bill>> bills) => [
  for (final bill in bills.requireValue) bill.id,
];

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('accounts and bills are still there after a restart', () async {
    final first = await _container([_bill('a')]);
    await first
        .read(accountsProvider.notifier)
        .edit(
          const SavedAccount(id: 'home', nickname: 'Bahay', accountNumber: '9'),
        );

    final second = ProviderContainer.test();
    final accounts = await second.read(accountsProvider.future);
    expect(accounts.first.nickname, 'Bahay');
    expect(accounts.first.accountNumber, '9');
    expect((await second.read(billsProvider.future)).single.id, 'a');
  });

  test('a number can be saved once, but any number can be blank', () async {
    final container = await _container();
    final notifier = container.read(accountsProvider.notifier);
    await expectLater(
      notifier.add(SavedAccount.create(nickname: 'Copy', accountNumber: '1')),
      throwsStateError,
    );
    await expectLater(
      notifier.edit(
        const SavedAccount(id: 'rental', nickname: 'X', accountNumber: '1'),
      ),
      throwsStateError,
    );
    await notifier.add(SavedAccount.create(nickname: 'Farm'));
    await notifier.edit(_home);
    expect(container.read(accountsProvider).requireValue, hasLength(3));
  });

  test('saving a bill twice replaces it', () async {
    final container = await _container([_bill('a'), _bill('a', amount: 75)]);
    expect(container.read(billsProvider).requireValue.single.amount, 75);
  });

  test('an account cannot have two bills for one month', () async {
    final container = await _container([_bill('a')]);
    final notifier = container.read(billsProvider.notifier);
    await expectLater(notifier.upsert(_bill('b')), throwsStateError);
    await notifier.upsert(_bill('c', account: 'rental'));
    expect(container.read(billsProvider).requireValue, hasLength(2));
  });

  test('changes made at the same time are all kept', () async {
    final container = await _container();
    final notifier = container.read(billsProvider.notifier);
    await Future.wait([
      for (var month = 1; month <= 5; month++)
        notifier.upsert(_bill('$month', month: month)),
    ]);
    final restarted = ProviderContainer.test();
    expect(await restarted.read(billsProvider.future), hasLength(5));
  });

  test('marking as paid records today, and can be undone', () async {
    final container = await _container([_bill('a')]);
    final notifier = container.read(billsProvider.notifier);
    Bill bill() => container.read(billsProvider).requireValue.single;

    await notifier.setPaid('a', true);
    expect(bill().paid, isTrue);
    expect(bill().paidDate, DateTime(2026, 12, 25));
    await notifier.setPaid('a', false);
    expect(bill().paid, isFalse);
    expect(bill().paidDate, isNull);
  });

  test('removing an account removes its bills and no others', () async {
    final container = await _container([
      _bill('a'),
      _bill('b', account: 'rental', amount: 50),
    ]);
    await container.read(accountsProvider.notifier).remove('home');
    expect(container.read(accountsProvider).requireValue.single.id, 'rental');
    expect(_ids(container.read(billsProvider)), ['b']);
    expect(container.read(totalDueProvider).requireValue, 50);
  });

  test('totals count unpaid bills of saved accounts only', () async {
    final container = await _container([
      _bill('a', amount: 100),
      _bill('b', month: 11, amount: 40, paid: true),
      _bill('c', account: 'rental', amount: 25.5),
      _bill('d', account: 'gone', amount: 1000),
    ]);
    expect(container.read(totalDueProvider).requireValue, 125.5);
    expect(
      container.read(unpaidTotalForAccountProvider('home')).requireValue,
      100,
    );
  });

  test('nothing is due without bills', () async {
    final container = await _container();
    await container.read(billsProvider.future);
    expect(container.read(totalDueProvider).requireValue, 0);
  });

  test('bills run unpaid by due date, then paid newest first', () async {
    final container = await _container([
      _bill('paid-oct', month: 10, paid: true),
      _bill('no-date-sep', month: 9),
      _bill('due-jul', month: 7, dueDate: DateTime(2027, 1, 4)),
      _bill('paid-dec', paid: true),
      _bill('no-date-aug', month: 8),
      _bill('due-nov', month: 11, dueDate: DateTime(2026, 12, 4)),
      _bill('other', account: 'rental'),
    ]);
    expect(_ids(container.read(billsForAccountProvider('home'))), [
      'due-nov',
      'due-jul',
      'no-date-aug',
      'no-date-sep',
      'paid-dec',
      'paid-oct',
    ]);
  });

  test('the usage series runs oldest to newest', () async {
    final container = await _container([
      _bill('nov', month: 11, kwh: 5),
      _bill('sep', month: 9),
      _bill('dec', kwh: 7),
    ]);
    expect(_ids(container.read(usageSeriesForAccountProvider('home'))), [
      'sep',
      'nov',
      'dec',
    ]);
  });

  test('bills that cannot be read are neither totalled nor lost', () async {
    SharedPreferences.setMockInitialValues({'saved_bills': 'damaged'});
    final container = ProviderContainer.test(retry: (_, _) => null);
    await container.read(accountsProvider.notifier).add(_home);
    await expectLater(
      container.read(billsProvider.notifier).upsert(_bill('a')),
      throwsFormatException,
    );
    await expectLater(
      container.read(accountsProvider.notifier).remove('home'),
      throwsFormatException,
    );
    expect(container.read(totalDueProvider).hasError, isTrue);
    expect(container.read(accountsProvider).requireValue, hasLength(1));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('saved_bills'), 'damaged');
  });
}
