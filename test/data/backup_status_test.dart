import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siga_companion/data/backup_status.dart';
import 'package:siga_companion/data/backup_status_store.dart';

import '../helpers.dart';

final _today = DateTime(2026, 12, 25);

DateTime _daysAgo(int days) => DateTime(2026, 12, 25 - days, 23, 59);

bool _needed({
  int bills = 3,
  String accountId = 'home',
  BackupStatus status = const BackupStatus(),
}) => needsBackup(
  _today,
  accounts: const [home],
  bills: [
    for (var month = 1; month <= bills; month++)
      bill('$month', accountId: accountId, period: DateTime(2026, month)),
  ],
  status: status,
);

void main() {
  test('a backup is suggested from 3 bills on', () {
    expect(_needed(bills: 2), isFalse);
    expect(_needed(), isTrue);
    expect(_needed(accountId: 'deleted'), isFalse);
  });

  test('a backup is old after 90 days', () {
    bool after(int days) =>
        _needed(status: BackupStatus(lastBackup: _daysAgo(days)));
    expect(after(0), isFalse);
    expect(after(89), isFalse);
    expect(after(90), isTrue);
  });

  test('"Not now" lasts 30 days', () {
    bool after(int days) => _needed(
      status: BackupStatus(lastBackup: _daysAgo(200), hiddenOn: _daysAgo(days)),
    );
    expect(after(0), isFalse);
    expect(after(29), isFalse);
    expect(after(30), isTrue);
  });

  test('says how many months old a backup is', () {
    expect(backupMonths(_daysAgo(90), _today), 3);
    expect(backupMonths(_daysAgo(119), _today), 3);
    expect(backupMonths(_daysAgo(120), _today), 4);
  });

  group('on this device', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('nothing is known at first', () async {
      final status = await BackupStatusStore().load();
      expect((status.lastBackup, status.hiddenOn), (null, null));
    });

    test('both dates are kept', () async {
      await BackupStatusStore().save(
        BackupStatus(lastBackup: testNow, hiddenOn: _today),
      );
      final status = await BackupStatusStore().load();
      expect((status.lastBackup, status.hiddenOn), (testNow, _today));
    });

    for (final damaged in ['damaged', '[]', '{"lastBackup": 5}']) {
      test('$damaged counts as nothing', () async {
        SharedPreferences.setMockInitialValues({'backup_status': damaged});
        expect((await BackupStatusStore().load()).lastBackup, isNull);
      });
    }
  });
}
