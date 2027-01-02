import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/language.dart';
import 'core/theme.dart';
import 'features/accounts/home_screen.dart';
import 'providers.dart';

/// Texts do not depend on a context, so a new language has to reach every widget
/// this way. The open screens stay open.
void _rebuildAll(BuildContext context) => context.visitChildElements((element) {
  element.markNeedsBuild();
  _rebuildAll(element);
});

class SigaCompanionApp extends ConsumerWidget {
  const SigaCompanionApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(reminderScheduleProvider, (_, _) {});
    ref.listen(homeWidgetUpdateProvider, (_, _) {});
    ref.listen(languageProvider, (_, _) => _rebuildAll(context));
    return MaterialApp(
      title: 'SIGA Companion',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: ref.watch(themeModeProvider).value ?? ThemeMode.system,
      // For Flutter's own texts, such as in the date picker.
      locale: Locale(ref.watch(languageProvider).code),
      supportedLocales: [
        for (final language in Language.values) Locale(language.code),
      ],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const HomeScreen(),
    );
  }
}
