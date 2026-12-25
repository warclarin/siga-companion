import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:siga_companion/core/widgets/async_view.dart';

import '../helpers.dart';

void main() {
  testWidgets('shows a spinner while retrying after an error', (tester) async {
    final retry = Completer<String>();
    var calls = 0;
    final provider = FutureProvider<String>(
      (ref) => calls++ == 0 ? Future.error('offline') : retry.future,
    );
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) => AsyncView(
              value: ref.watch(provider),
              onRetry: () => ref.invalidate(provider),
              builder: Text.new,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Try again'), findsNothing);

    retry.complete('Loaded');
    await tester.pumpAndSettle();
    expect(find.text('Loaded'), findsOneWidget);
  });

  testWidgets('a long error still fits a small space at large text', (
    tester,
  ) async {
    useNarrowLargeText(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 200,
            child: AsyncView<String>(
              value: const AsyncError('offline', StackTrace.empty),
              onRetry: () {},
              errorMessage: 'Your saved accounts could not be loaded.',
              builder: Text.new,
            ),
          ),
        ),
      ),
    );
    await tester.ensureVisible(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Try again').hitTestable(), findsOneWidget);
  });
}
