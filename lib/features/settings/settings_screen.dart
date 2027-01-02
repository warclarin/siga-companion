import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/widgets/actions.dart';
import '../../core/widgets/surfaces.dart';
import '../../providers.dart';
import '../backup/backup_section.dart';
import '../reminders/reminders_section.dart';
import 'about_section.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Settings')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.md, Gap.sm, Gap.md, Gap.lg),
        children: [
          const SectionHeader('Theme'),
          AppCard(
            padding: EdgeInsets.zero,
            child: RadioGroup<ThemeMode>(
              groupValue: ref.watch(themeModeProvider).value,
              onChanged: (mode) => saveOrWarn(
                context,
                () => ref.read(themeModeProvider.notifier).choose(mode!),
              ),
              child: const Column(
                children: [
                  RadioListTile(
                    value: ThemeMode.system,
                    title: Text('Same as phone'),
                    secondary: Icon(Icons.brightness_auto_outlined),
                  ),
                  RadioListTile(
                    value: ThemeMode.light,
                    title: Text('Light'),
                    secondary: Icon(Icons.light_mode_outlined),
                  ),
                  RadioListTile(
                    value: ThemeMode.dark,
                    title: Text('Dark'),
                    secondary: Icon(Icons.dark_mode_outlined),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Gap.lg),
          const RemindersSection(),
          const SizedBox(height: Gap.lg),
          const BackupSection(),
          const SizedBox(height: Gap.lg),
          const AboutSection(),
        ],
      ),
    ),
  );
}
