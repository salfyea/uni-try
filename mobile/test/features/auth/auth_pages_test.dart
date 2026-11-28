import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/data/auth_repository.dart';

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
    // Akun demo baru belum punya profil, jadi diarahkan ke kuis seperti pengguna baru.
    expect(h.location, '/quiz');
  });
}
