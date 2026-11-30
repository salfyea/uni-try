import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/bootstrap.dart';
import 'package:unitry/core/auth/token_store.dart';
import 'package:unitry/core/config.dart';

void main() {
  testWidgets('a fresh device starts at the welcome, then the login screen', (
    tester,
  ) async {
    final app = await tester.runAsync(
      () => bootstrap(
        AppConfig(useMock: true, apiBaseUrl: Uri.parse('http://unused')),
        tokens: MemoryTokenStore(),
      ),
    );
    await tester.pumpWidget(app!);
    await tester.pumpAndSettle();
    expect(find.text('Coba dulu, gabung belakangan'), findsOneWidget);
    await tester.tap(find.byKey(const Key('welcome-skip')));
    await tester.pumpAndSettle();
    expect(find.text('Masuk'), findsWidgets);
  });

  testWidgets('a saved token skips the login screen', (tester) async {
    final tokens = MemoryTokenStore();
    await tokens.write('mock-token');
    final app = await tester.runAsync(
      () => bootstrap(
        AppConfig(useMock: true, apiBaseUrl: Uri.parse('http://unused')),
        tokens: tokens,
      ),
    );
    await tester.pumpWidget(app!);
    await tester.pumpAndSettle();
    expect(find.text('Masuk'), findsNothing);
  });
}
