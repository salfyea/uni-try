import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:unitry/bootstrap.dart';
import 'package:unitry/core/auth/token_store.dart';
import 'package:unitry/core/config.dart';

// Akun uji diberikan saat menjalankan, tidak pernah ditulis di repo.
const _email = String.fromEnvironment('SMOKE_EMAIL');
const _password = String.fromEnvironment('SMOKE_PASSWORD');

/// Menunggu jaringan nyata (server Render bisa butuh ~1 menit untuk bangun).
Future<void> pumpUntil(
  WidgetTester t,
  Finder f, {
  Duration timeout = const Duration(seconds: 90),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await t.pump(const Duration(milliseconds: 500));
    if (f.evaluate().isNotEmpty) return;
  }
  throw TestFailure('Tidak muncul dalam $timeout: $f');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final config = AppConfig.fromEnvironment();

  // Hanya membaca data: staging dipakai bersama, jadi smoke test tidak booking apa pun.
  testWidgets('staging smoke: login, explore, activity detail', (tester) async {
    await tester.pumpWidget(
      await bootstrap(config, tokens: MemoryTokenStore()),
    );
    await pumpUntil(tester, find.byKey(const Key('email')));

    await tester.enterText(find.byKey(const Key('email')), _email);
    await tester.enterText(find.byKey(const Key('password')), _password);
    await tester.tap(find.byKey(const Key('submit')));
    await pumpUntil(tester, find.byType(NavigationBar));

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Jelajah'),
      ),
    );
    await pumpUntil(tester, find.byType(ListTile));

    await tester.tap(find.byType(ListTile).first);
    await pumpUntil(tester, find.text('Jadwal'));
  }, skip: config.useMock || _email.isEmpty || _password.isEmpty);
}
