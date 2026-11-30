import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:unitry/core/api/api_client.dart';
import 'package:unitry/core/auth/demo_account.dart';
import 'package:unitry/core/auth/token_store.dart';
import 'package:unitry/data/auth_repository.dart';
import 'package:unitry/features/auth/auth_controller.dart';

import '../../support/app_harness.dart';

Future<void> fill(WidgetTester t, String key, String text) =>
    t.enterText(find.byKey(Key(key)), text);

void main() {
  testWidgets('login with a wrong password shows the server message', (
    tester,
  ) async {
    await pumpApp(tester, initial: '/login');
    await fill(tester, 'email', 'a@mahasiswa.itb.ac.id');
    await fill(tester, 'password', 'pendek');
    await tester.tap(find.byKey(const Key('submit')));
    await tester.pumpAndSettle();

    expect(find.text('email atau kata sandi salah'), findsOneWidget);
  });

  testWidgets('login success lands on home', (tester) async {
    final h = await pumpApp(tester, initial: '/login');
    await fill(tester, 'email', 'a@mahasiswa.itb.ac.id');
    await fill(tester, 'password', 'rahasia123');
    await tester.tap(find.byKey(const Key('submit')));
    await tester.pumpAndSettle();

    expect(h.location, '/home');
  });

  testWidgets('register needs consent before the button works', (tester) async {
    await pumpApp(tester, initial: '/register');
    await fill(tester, 'email', 'a@mahasiswa.itb.ac.id');
    await fill(tester, 'password', 'rahasia123');

    final button = tester.widget<FilledButton>(find.byKey(const Key('submit')));
    expect(button.onPressed, isNull);
  });

  testWidgets(
    'register rejects a non-campus email without calling the server',
    (tester) async {
      final auth = fakeAuth();
      await pumpApp(tester, auth: auth, initial: '/register');
      await fill(tester, 'email', 'a@gmail.com');
      await fill(tester, 'password', 'rahasia123');
      await tester.tap(find.byKey(const Key('consent')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('submit')));
      await tester.pumpAndSettle();

      expect(
        find.text('Pakai email @mahasiswa.itb.ac.id atau @ui.ac.id'),
        findsOneWidget,
      );
      expect(auth.pendingEmail, isNull);
    },
  );

  testWidgets('register then verify with the right code signs in', (
    tester,
  ) async {
    final h = await pumpApp(tester, initial: '/register');
    await fill(tester, 'email', 'a@mahasiswa.itb.ac.id');
    await fill(tester, 'password', 'rahasia123');
    await tester.tap(find.byKey(const Key('consent')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('submit')));
    await tester.pumpAndSettle();
    expect(h.location, '/verify');

    await fill(tester, 'code', '000000');
    await tester.tap(find.byKey(const Key('submit')));
    await tester.pumpAndSettle();
    expect(find.text('Kode salah atau kedaluwarsa'), findsOneWidget);

    await fill(tester, 'code', FakeAuthRepository.demoCode);
    await tester.tap(find.byKey(const Key('submit')));
    await tester.pumpAndSettle();
    expect(h.location, '/home');
  });

  testWidgets('a login error does not follow the user to register', (
    tester,
  ) async {
    await pumpApp(tester, initial: '/login');
    await fill(tester, 'email', 'a@mahasiswa.itb.ac.id');
    await fill(tester, 'password', 'pendek');
    await tester.tap(find.byKey(const Key('submit')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Belum punya akun? Daftar'));
    await tester.pumpAndSettle();

    expect(find.text('email atau kata sandi salah'), findsNothing);
  });

  testWidgets('login has no SSO buttons and offers a one-tap demo account', (
    tester,
  ) async {
    final h = await pumpApp(tester, initial: '/login', profile: null);
    expect(find.textContaining('SSO'), findsNothing);
    expect(find.byKey(const Key('sso_itb_button')), findsNothing);
    expect(find.byKey(const Key('sso')), findsNothing);
    expect(find.textContaining(FakeAuthRepository.demoEmail), findsOneWidget);

    await tester.tap(find.byKey(const Key('demo-login')));
    await tester.pumpAndSettle();
    // Akun demo baru belum punya profil, jadi diarahkan ke Tri Quest seperti pengguna baru.
    expect(h.location, '/quest');
  });

  testWidgets('a demo account from the build config shows up with a real repo', (
    tester,
  ) async {
    // Repo bukan Fake: kartu demo hanya muncul bila build diberi kredensialnya.
    final auth = AuthController(
      _realRepo(),
      MemoryTokenStore(),
      demo: const DemoAccount('demo@mahasiswa.itb.ac.id', 'demo-unitry-2026'),
    );
    await pumpApp(tester, auth: auth, initial: '/login');
    expect(find.textContaining('demo-unitry-2026'), findsOneWidget);
    expect(find.byKey(const Key('demo-login')), findsOneWidget);
  });

  testWidgets('without demo config a real repo offers a password-free demo', (
    tester,
  ) async {
    final auth = AuthController(_realRepo(), MemoryTokenStore());
    await pumpApp(tester, auth: auth, initial: '/login');
    expect(find.text('Akun demo'), findsOneWidget);
    expect(find.byKey(const Key('demo-login')), findsOneWidget);
    // Tidak ada kata sandi yang ditampilkan: servernya yang menerbitkan sesi.
    expect(find.byKey(const Key('demo-credentials')), findsNothing);
  });
}

/// Repo bukan Fake: tidak pernah dipanggil di tes ini.
AuthRepository _realRepo() => HttpAuthRepository(
  ApiClient(
    baseUrl: Uri.parse('https://api.test'),
    client: MockClient((_) async => http.Response('{}', 200)),
    readToken: () async => null,
  ),
);
