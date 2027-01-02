import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../language.dart';
import '../theme.dart';

/// Shows a spinner, an error with a retry button, or the loaded data.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    super.key,
    required this.value,
    required this.onRetry,
    required this.builder,
    this.errorMessage,
  });

  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final Widget Function(T data) builder;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) => value.when(
    // Retrying after an error shows the spinner; refreshing data keeps the data.
    skipLoadingOnRefresh: !value.hasError,
    data: builder,
    loading: () => const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: CircularProgressIndicator(),
      ),
    ),
    error: (_, _) => Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              errorMessage ??
                  t(
                    'Something went wrong while loading this.',
                    'May naging problema sa pag-load nito.',
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            FilledButton(
              style: quietButtonStyle(context),
              onPressed: onRetry,
              child: Text(t('Try again', 'Subukan ulit')),
            ),
          ],
        ),
      ),
    ),
  );
}
