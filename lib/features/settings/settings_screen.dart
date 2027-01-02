import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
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
    appBar: AppBar(title: Text(t('Settings', 'Mga setting'))),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.md, Gap.sm, Gap.md, Gap.lg),
        children: [
          SectionHeader(t('Theme', 'Tema')),
          AppCard(
            padding: EdgeInsets.zero,
            child: RadioGroup<ThemeMode>(
              groupValue: ref.watch(themeModeProvider).value,
              onChanged: (mode) => saveOrWarn(
                context,
                () => ref.read(themeModeProvider.notifier).choose(mode!),
              ),
              child: Column(
                children: [
                  RadioListTile(
                    value: ThemeMode.system,
                    title: Text(t('Same as phone', 'Gaya ng sa phone')),
                    secondary: Icon(Icons.brightness_auto_outlined),
                  ),
                  RadioListTile(
                    value: ThemeMode.light,
                    title: Text(t('Light', 'Maliwanag')),
                    secondary: Icon(Icons.light_mode_outlined),
                  ),
                  RadioListTile(
                    value: ThemeMode.dark,
                    title: Text(t('Dark', 'Madilim')),
                    secondary: Icon(Icons.dark_mode_outlined),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Gap.lg),
          // In both languages, for whoever cannot read the one it is in.
          const SectionHeader('Language / Wika'),
          AppCard(
            padding: EdgeInsets.zero,
            child: RadioGroup<Language>(
              groupValue: ref.watch(languageProvider),
              onChanged: (language) => saveOrWarn(
                context,
                () => ref.read(languageProvider.notifier).choose(language!),
              ),
              child: Column(
                children: [
                  for (final language in Language.values)
                    RadioListTile(value: language, title: Text(language.label)),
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
