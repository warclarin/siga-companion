import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siga_companion/app.dart';

void main() {
  testWidgets('app starts on the home screen', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ProviderScope(child: SigaCompanionApp()));
    await tester.pumpAndSettle();
    expect(find.text('SIGA Companion'), findsOneWidget);
  });
}
