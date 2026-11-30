import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/core/storage/local_store.dart';
import 'package:unitry/features/onboarding/app_tour.dart';

import '../../support/app_harness.dart';

Future<void> tap(WidgetTester t, String key) async {
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

void main() {
  group('AppTourGate', () {
    test('is pending until dismissed, remembers it, and can restart', () async {
      final store = MemoryLocalStore();
      final gate = await AppTourGate.load(store);
      expect(gate.pending, isTrue);
      await gate.dismiss();
      expect((await AppTourGate.load(store)).pending, isFalse);
      gate.restart();
      expect(gate.pending, isTrue);
      await Future<void>.delayed(Duration.zero);
      expect((await AppTourGate.load(store)).pending, isTrue);
    });
  });

  group('home tour', () {
    testWidgets('does not appear for a device that has seen it', (t) async {
      await pumpApp(
        t,
        auth: await signedIn(),
        tour: AppTourGate(MemoryLocalStore(), pending: false),
      );
      expect(find.byKey(const Key('tour-card')), findsNothing);
    });

    testWidgets('walks through the five tabs and then stops', (t) async {
      final store = MemoryLocalStore();
      final gate = AppTourGate(store, pending: true);
      await pumpApp(t, auth: await signedIn(), tour: gate);
      expect(find.text('Langkah 1 dari 5'), findsOneWidget);
      expect(find.text('Beranda'), findsWidgets);
      await tap(t, 'tour-next');
      expect(find.text('Langkah 2 dari 5'), findsOneWidget);
      expect(find.byKey(const Key('tour-back')), findsOneWidget);
      await tap(t, 'tour-back');
      expect(find.text('Langkah 1 dari 5'), findsOneWidget);
      for (var i = 0; i < 4; i++) {
        await tap(t, 'tour-next');
      }
      expect(find.text('Langkah 5 dari 5'), findsOneWidget);
      expect(find.text('Selesai'), findsOneWidget);
      await tap(t, 'tour-next');
      expect(find.byKey(const Key('tour-card')), findsNothing);
      expect(await store.read(AppTourGate.storageKey), isNotNull);
    });

    testWidgets('skip ends it right away and the page underneath works', (
      t,
    ) async {
      final gate = AppTourGate(MemoryLocalStore(), pending: true);
      final h = await pumpApp(t, auth: await signedIn(), tour: gate);
      await tap(t, 'tour-skip');
      expect(find.byKey(const Key('tour-card')), findsNothing);
      await t.tap(find.text('Jelajah').last);
      await t.pumpAndSettle();
      expect(h.location, '/explore');
    });

    testWidgets('the tour can be replayed from the profile', (t) async {
      final gate = AppTourGate(MemoryLocalStore(), pending: false);
      final h = await pumpApp(
        t,
        auth: await signedIn(),
        initial: '/profile',
        tour: gate,
      );
      await t.ensureVisible(find.byKey(const Key('replay-tour')));
      await t.tap(find.byKey(const Key('replay-tour')));
      await t.pumpAndSettle();
      expect(h.location, '/home');
      expect(find.text('Langkah 1 dari 5'), findsOneWidget);
    });
  });
}
