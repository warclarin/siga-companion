import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/widgets/actions.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/reminders.dart';
import '../../providers.dart';

/// Chooses which reminders to get.
class RemindersSection extends ConsumerWidget {
  const RemindersSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings =
        ref.watch(reminderSettingsProvider).value ?? const ReminderSettings();
    final anyOn =
        settings.dueDates || settings.readingDay || settings.missingBill;
    final blocked =
        anyOn && ref.watch(notificationsAllowedProvider).value == false;

    Widget choice(
      IconData icon,
      String title,
      String subtitle,
      bool isOn,
      ReminderSettings Function(ReminderSettings settings, bool on) change,
    ) => SwitchListTile(
      secondary: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      value: isOn,
      onChanged: (on) => _set(context, ref, on, (s) => change(s, on)),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(
          'Reminders',
          subtitle: 'Notifications come at about 9 in the morning.',
        ),
        if (blocked)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: ErrorMessage(
              'Your phone is blocking notifications. Allow them for SIGA '
              'Companion in your phone’s settings.',
            ),
          ),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: Gap.sm),
          child: Column(
            children: [
              choice(
                Icons.event_outlined,
                'Due dates',
                '3 days before, and on the day',
                settings.dueDates,
                (s, on) => s.copyWith(dueDates: on),
              ),
              choice(
                Icons.electric_meter_outlined,
                'Reading day',
                'On the day you set in each account',
                settings.readingDay,
                (s, on) => s.copyWith(readingDay: on),
              ),
              choice(
                Icons.receipt_long_outlined,
                'Missing bill',
                'On the last day of the month',
                settings.missingBill,
                (s, on) => s.copyWith(missingBill: on),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _set(
    BuildContext context,
    WidgetRef ref,
    bool on,
    ReminderSettings Function(ReminderSettings) change,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final notifier = ref.read(reminderSettingsProvider.notifier);
    if (on && !await notifier.askPhone()) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Allow notifications for SIGA Companion in your phone’s settings '
            'first.',
          ),
        ),
      );
      return;
    }
    if (!context.mounted) return;
    await saveOrWarn(
      context,
      () => notifier.change((s) => change(s).copyWith(answered: true)),
    );
  }
}
