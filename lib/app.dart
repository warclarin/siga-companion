import 'package:material_ui/material_ui.dart';

import 'core/theme.dart';
import 'features/accounts/home_screen.dart';

class SigaCompanionApp extends StatelessWidget {
  const SigaCompanionApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'SIGA Companion',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    home: const HomeScreen(),
  );
}
