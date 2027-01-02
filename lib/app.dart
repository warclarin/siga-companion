import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/theme.dart';
import 'features/accounts/home_screen.dart';
import 'providers.dart';

class SigaCompanionApp extends ConsumerWidget {
  const SigaCompanionApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(reminderScheduleProvider, (_, _) {});
    ref.listen(homeWidgetUpdateProvider, (_, _) {});
    return MaterialApp(
      title: 'SIGA Companion',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: ref.watch(themeModeProvider).value ?? ThemeMode.system,
      home: const HomeScreen(),
    );
  }
}
