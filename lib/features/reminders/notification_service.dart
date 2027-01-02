import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' show TZDateTime, UTC;

import '../../core/language.dart';
import '../../core/theme.dart' show brandOrange;
import '../../data/reminders.dart';

/// Overridden in tests, which have no phone to show notifications.
final notificationServiceProvider = Provider<NotificationService>(
  (ref) => PhoneNotifications(),
);

abstract interface class NotificationService {
  /// Whether the phone lets the app show notifications.
  Future<bool> isAllowed();

  /// Asks the user, unless they have already answered. True if allowed.
  Future<bool> requestPermission();

  /// Makes [reminders] the only ones to come, and clears those on show.
  Future<void> replaceAll(List<Reminder> reminders);
}

/// The phone keeps the schedule and shows the notifications, also when the app
/// is closed. Nothing goes over the internet.
class PhoneNotifications implements NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  late final Future<void> _ready = _start();

  Future<void> _start() => _plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('ic_notification'),
      // The permission is only asked for when the user turns reminders on.
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestSoundPermission: false,
        requestBadgePermission: false,
      ),
    ),
  );

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation();

  IOSFlutterLocalNotificationsPlugin? get _ios =>
      _plugin.resolvePlatformSpecificImplementation();

  @override
  Future<bool> isAllowed() async {
    await _ready;
    return await _android?.areNotificationsEnabled() ??
        (await _ios?.checkPermissions())?.isEnabled ??
        false;
  }

  @override
  Future<bool> requestPermission() async {
    await _ready;
    return await _android?.requestNotificationsPermission() ??
        await _ios?.requestPermissions(alert: true, sound: true) ??
        false;
  }

  @override
  Future<void> replaceAll(List<Reminder> reminders) async {
    await _ready;
    await _plugin.cancelAll();
    for (final (id, reminder) in reminders.indexed) {
      await _plugin.zonedSchedule(
        id: id,
        title: reminder.title,
        body: reminder.body,
        // The same moment, whatever the zone is called.
        scheduledDate: TZDateTime.from(reminder.time, UTC),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'bill_reminders',
            t('Bill reminders', 'Mga paalala sa bill'),
            channelDescription: t(
              'Due dates, reading days and missing bills',
              'Mga due date, araw ng pagbasa ng metro at kulang na bill',
            ),
            category: AndroidNotificationCategory.reminder,
            color: brandOrange,
            styleInformation: BigTextStyleInformation(reminder.body),
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        // A few minutes late is fine, and needs no extra permission.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}
