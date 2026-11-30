import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/core/storage/local_store.dart';
import 'package:unitry/features/onboarding/onboarding_widgets.dart';
import 'package:unitry/features/onboarding/welcome_gate.dart';
import 'package:unitry/features/onboarding/welcome_page.dart';

import '../../support/app_harness.dart';

Future<void> fill(WidgetTester t, String key, String text) =>
    t.enterText(find.byKey(Key(key)), text);

class _BrokenStore extends LocalStore {
  @override
  Future<String?> read(String key) => throw StateError('rusak');
  @override
  Future<void> write(String key, String value) => throw StateError('rusak');
  @override
  Future<void> remove(String key) => throw StateError('rusak');
}

Future<void> registerUntilVerify(WidgetTester t) async {
  await fill(t, 'email', 'a@mahasiswa.itb.ac.id');
  await fill(t, 'password', 'rahasia123');
  await t.tap(find.byKey(const Key('consent')));
  await t.pump();
  await t.tap(find.byKey(const Key('submit')));
  await t.pumpAndSettle();
}

void main() {
  group('WelcomeGate', () {
    test('is pending until dismissed, and remembers it', () async {
      final store = MemoryLocalStore();
      final gate = await WelcomeGate.load(store);
      expect(gate.pending, isTrue);
      await gate.dismiss();
      expect(gate.pending, isFalse);
      expect((await WelcomeGate.load(store)).pending, isFalse);
    });

    test('a broken store does not block the app', () async {
      final gate = await WelcomeGate.load(_BrokenStore());
      expect(gate.pending, isTrue);
      await gate.dismiss();
      expect(gate.pending, isFalse);
    });
  });

  group('welcome screens', () {
    testWidgets('a new device lands on the welcome, not the login', (t) async {
      final h = await pumpApp(
        t,
        welcome: WelcomeGate(MemoryLocalStore(), pending: true),
      );
      expect(h.location, '/welcome');
      expect(find.byType(WelcomePage), findsOneWidget);
      expect(find.text('Coba dulu, gabung belakangan'), findsOneWidget);
    });

    testWidgets('a device that has seen it goes straight to login', (t) async {
      final h = await pumpApp(
        t,
        welcome: WelcomeGate(MemoryLocalStore(), pending: false),
      );
      expect(h.location, '/login');
    });

    testWidgets('skip goes to login and is remembered', (t) async {
      final store = MemoryLocalStore();
      final h = await pumpApp(t, welcome: WelcomeGate(store, pending: true));
      await t.tap(find.byKey(const Key('welcome-skip')));
      await t.pumpAndSettle();
      expect(h.location, '/login');
      expect(await store.read(WelcomeGate.storageKey), isNotNull);
    });

    testWidgets('three cards lead to the register screen', (t) async {
      final h = await pumpApp(
        t,
        welcome: WelcomeGate(MemoryLocalStore(), pending: true),
      );
      await t.tap(find.byKey(const Key('welcome-next')));
      await t.pumpAndSettle();
      expect(find.text('Sesi 20 sampai 60 menit'), findsOneWidget);
      await t.tap(find.byKey(const Key('welcome-next')));
      await t.pumpAndSettle();
      expect(find.text('Kumpulkan stempel Passport'), findsOneWidget);
      await t.tap(find.byKey(const Key('welcome-next')));
      await t.pumpAndSettle();
      expect(h.location, '/register');
    });

    testWidgets('deep links to register skip the welcome', (t) async {
      final h = await pumpApp(
        t,
        initial: '/register',
        welcome: WelcomeGate(MemoryLocalStore(), pending: true),
      );
      expect(h.location, '/register');
    });
  });

  group('auth screens', () {
    testWidgets('register shows the steps and rates the password', (t) async {
      await pumpApp(t, initial: '/register');
      expect(find.text('Verifikasi'), findsOneWidget);
      expect(find.text('Tri Quest'), findsOneWidget);
      await fill(t, 'password', 'a');
      await t.pump();
      expect(find.text('Masih lemah'), findsOneWidget);
      await fill(t, 'password', 'Rahasia-Banget-2026');
      await t.pump();
      expect(find.text('Kuat'), findsOneWidget);
    });

    testWidgets('the password can be shown and hidden', (t) async {
      await pumpApp(t, initial: '/register');
      TextField field() =>
          t.widget<TextField>(find.byKey(const Key('password')));
      expect(field().obscureText, isTrue);
      await t.tap(find.byKey(const Key('toggle-password')));
      await t.pump();
      expect(field().obscureText, isFalse);
    });

    testWidgets('verify keeps only digits and fills one slot each', (t) async {
      await pumpApp(t, initial: '/register');
      await registerUntilVerify(t);
      await fill(t, 'code', '12ab34');
      await t.pump();
      expect(
        t.widget<TextField>(find.byKey(const Key('code'))).controller!.text,
        '1234',
      );
      Color slot(int i) =>
          t.widget<Container>(find.byKey(Key('code-slot-$i'))).color!;
      expect(slot(0), slot(3));
      expect(slot(0), isNot(slot(4)));
    });

    testWidgets('resend starts a cooldown and then comes back', (t) async {
      await pumpApp(t, initial: '/register');
      await registerUntilVerify(t);
      await t.tap(find.byKey(const Key('resend')));
      await t.pump();
      await t.pump();
      expect(find.textContaining('Kirim ulang dalam'), findsOneWidget);
      expect(
        t.widget<TextButton>(find.byKey(const Key('resend'))).onPressed,
        isNull,
      );
      await t.pump(const Duration(seconds: 61));
      expect(find.text('Kirim ulang kode'), findsOneWidget);
    });
  });

  group('PasswordMeter.score', () {
    test('rates length and variety', () {
      expect(PasswordMeter.score(''), 0);
      expect(PasswordMeter.score('abc'), 1);
      expect(PasswordMeter.score('abcdefgh'), 1);
      expect(PasswordMeter.score('abcdef12'), 2);
      expect(PasswordMeter.score('Abcdef123456'), 4);
    });
  });
}
