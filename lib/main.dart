import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';

void main() {
  runApp(
    // Errors show a "Try again" button instead of retrying silently.
    ProviderScope(retry: (_, _) => null, child: const SigaCompanionApp()),
  );
}
