import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'features/settings/about_section.dart';
import 'providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicense();
  // Errors show a "Try again" button instead of retrying silently.
  final container = ProviderContainer(retry: (_, _) => null);
  try {
    // Loaded first, so the app does not open in the wrong theme for a moment.
    await container.read(themeModeProvider.future);
  } catch (_) {
    // The app follows the phone's theme instead.
  }
  try {
    await container.read(languageProvider.notifier).load();
  } catch (_) {
    // The app opens in English instead.
  }
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const SigaCompanionApp(),
    ),
  );
  unawaited(deleteUnusedReceipts(container));
}
