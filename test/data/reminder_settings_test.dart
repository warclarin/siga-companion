import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siga_companion/data/models/saved_account.dart';
import 'package:siga_companion/data/reminders.dart';
import 'package:siga_companion/features/reminders/notification_service.dart';
import 'package:siga_companion/providers.dart';

import '../helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeNotifications phone;
  late DateTime now;

  /// The app's state after a start, with whatever is saved.
  Future<ProviderContainer> start() async {
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        clockProvider.overrideWithValue(() => now),
        notificationServiceProvider.overrideWithValue(phone),
      ],
    );
    addTearDown(container.dispose);
    container.listen(reminderScheduleProvider, (_, _) {});
    await pumpEventQueue();
    return container;
  }

  Future<void> change(
    ProviderContainer container,
    ReminderSettings Function(ReminderSettings) change,
  ) async {
    await container.read(reminderSettingsProvider.notifier).change(change);
    await pumpEventQueue();
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    phone = FakeNotifications();
    now = testNow;
  });

  group('settings', () {
    test('everything is off and unanswered at first', () async {
      final settings = await (await start()).read(
        reminderSettingsProvider.future,
      );
      expect(settings.dueDates, isFalse);
      expect(settings.readingDay, isFalse);
      expect(settings.missingBill, isFalse);
      expect(settings.answered, isFalse);
      expect(settings.hiddenMonth, isNull);
    });

    test('are kept after a restart', () async {
      await change(
        await start(),
        (s) => s.copyWith(
          readingDay: true,
          answered: true,
          hiddenMonth: DateTime(2026, 12),
        ),
      );
      final settings = await (await start()).read(
        reminderSettingsProvider.future,
      );
      expect(settings.dueDates, isFalse);
      expect(settings.readingDay, isTrue);
      expect(settings.answered, isTrue);
      expect(settings.hiddenMonth, DateTime(2026, 12));
    });

    test('damaged settings count as not set', () async {
      for (final saved in ['x', '[]', '{"dueDates":"yes","hiddenMonth":7}']) {
        SharedPreferences.setMockInitialValues({'reminder_settings': saved});
        final settings = await (await start()).read(
          reminderSettingsProvider.future,
        );
        expect(settings.dueDates, isFalse, reason: saved);
        expect(settings.hiddenMonth, isNull, reason: saved);
      }
    });
  });

  group('the schedule', () {
    final due = bill(
      '1',
      period: DateTime(2026, 12),
      dueDate: DateTime(2027, 1, 4),
    );
    List<String> titles() => [for (final r in phone.scheduled) r.title];

    test('follows the settings', () async {
      final app = await start();
      await app.read(accountsProvider.notifier).add(home);
      await app.read(billsProvider.notifier).upsert(due);
      await pumpEventQueue();
      expect(titles(), isEmpty);

      await change(app, (s) => s.copyWith(dueDates: true));
      expect(titles(), ['Home bill due in 3 days', 'Home bill due today']);

      await change(app, (s) => s.copyWith(dueDates: false));
      expect(titles(), isEmpty);
    });

    test('follows the bills and accounts', () async {
      final app = await start();
      await change(app, (s) => s.copyWith(dueDates: true));
      await app.read(accountsProvider.notifier).add(home);
      await app.read(billsProvider.notifier).upsert(due);
      await pumpEventQueue();
      expect(titles(), hasLength(2));

      await app.read(billsProvider.notifier).setPaid('1', true);
      await pumpEventQueue();
      expect(titles(), isEmpty);

      await app.read(billsProvider.notifier).setPaid('1', false);
      await app
          .read(accountsProvider.notifier)
          .edit(const SavedAccount(id: 'home', nickname: 'Bahay'));
      await pumpEventQueue();
      expect(titles().first, 'Bahay bill due in 3 days');

      await app.read(accountsProvider.notifier).remove('home');
      await pumpEventQueue();
      expect(titles(), isEmpty);
    });

    test('is made again when the app starts', () async {
      final app = await start();
      await app.read(accountsProvider.notifier).add(home);
      await app.read(billsProvider.notifier).upsert(due);
      await change(app, (s) => s.copyWith(dueDates: true));

      phone = FakeNotifications();
      now = DateTime(2027, 1, 2);
      await start();
      expect(titles(), ['Home bill due today']);
    });

    test('is left alone while the bills cannot be read', () async {
      SharedPreferences.setMockInitialValues({
        'saved_bills': 'damaged',
        'reminder_settings': '{"dueDates":true}',
      });
      await start();
      expect(phone.replaced, 0);
    });

    test('a failure does not stop a bill from being saved', () async {
      phone.fails = true;
      final app = await start();
      await change(app, (s) => s.copyWith(dueDates: true));
      await app.read(accountsProvider.notifier).add(home);
      await app.read(billsProvider.notifier).upsert(due);
      await pumpEventQueue();
      expect(await app.read(billsProvider.future), hasLength(1));

      // And the next change is scheduled again.
      phone.fails = false;
      await app.read(billsProvider.notifier).setPaid('1', false);
      await pumpEventQueue();
      expect(titles(), hasLength(2));
    });

    test('ends with the latest change when the phone is slow', () async {
      final app = await start();
      await change(app, (s) => s.copyWith(dueDates: true));
      await app.read(accountsProvider.notifier).add(home);
      phone.delay = const Duration(milliseconds: 20);
      await app.read(billsProvider.notifier).upsert(due);
      await pumpEventQueue();
      await app.read(billsProvider.notifier).setPaid('1', true);
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(phone.atOnce, 1);
      expect(titles(), isEmpty);
    });
  });
}
