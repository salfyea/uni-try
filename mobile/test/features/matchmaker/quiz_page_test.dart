import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/models/enums.dart';

import '../../support/app_harness.dart';

bool enabled(WidgetTester t, String key) =>
    t.widget<FilledButton>(find.byKey(Key(key))).onPressed != null;

Future<void> tapText(WidgetTester t, String text) async {
  await t.ensureVisible(find.text(text));
  await t.tap(find.text(text));
  await t.pumpAndSettle();
}

Future<void> next(WidgetTester t) async {
  await t.tap(find.byKey(const Key('next')));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('an empty interest catalog still lets students continue', (
    tester,
  ) async {
    await pumpApp(
      tester,
      auth: await signedIn(),
      profile: null,
      initial: '/quiz',
      seed: (store) => store.put('tags', []),
    );
    expect(find.textContaining('Belum ada topik'), findsOneWidget);
    await next(tester);
    expect(find.text('Langkah 2 dari 5'), findsOneWidget);
  });

  testWidgets('the old quiz stays reachable for a user without a profile', (
    tester,
  ) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      profile: null,
      initial: '/quiz',
    );
    expect(h.location, '/quiz');
  });

  testWidgets('next stays disabled until required answers are given', (
    tester,
  ) async {
    await pumpApp(
      tester,
      auth: await signedIn(),
      profile: null,
      initial: '/quiz',
    );
    expect(enabled(tester, 'next'), isFalse);
    await tapText(tester, 'Desain');
    expect(enabled(tester, 'next'), isTrue);
  });

  testWidgets(
    'completing the quiz saves the answers and shows recommendations',
    (tester) async {
      final h = await pumpApp(
        tester,
        auth: await signedIn(),
        profile: null,
        initial: '/quiz',
      );

      await tapText(tester, 'Desain');
      await tapText(tester, 'Robotika');
      await next(tester);
      await tapText(tester, 'Cari teman proyek');
      await next(tester);
      await tapText(tester, 'Pernah mencoba');
      await next(tester);
      await tapText(tester, 'Jatinangor');
      expect(enabled(tester, 'next'), isFalse);
      await tapText(tester, 'Sel · sore');
      await next(tester);
      await tapText(tester, 'Kelompok kecil');
      await tapText(tester, '30 menit');
      await next(tester);

      expect(h.location, '/recommendations');
      final saved = h.store.json('profile') as Map;
      expect(saved['interests'], ['desain', 'robotika']);
      expect(saved['goals'], ['teman-proyek']);
      expect(saved['experience_level'], ExperienceLevel.intermediate.wire);
      expect(saved['campus'], 'jatinangor');
      expect(saved['slots'], [
        {'weekday': 1, 'part': 'sore'},
      ]);
      expect(saved['format_prefs'], ['small_group']);
      expect(saved['max_duration_min'], 30);
    },
  );

  testWidgets('going back keeps earlier answers', (tester) async {
    await pumpApp(
      tester,
      auth: await signedIn(),
      profile: null,
      initial: '/quiz',
    );
    await tapText(tester, 'Desain');
    await next(tester);
    await tester.tap(find.byKey(const Key('back')));
    await tester.pumpAndSettle();

    final chip = tester.widget<FilterChip>(
      find.widgetWithText(FilterChip, 'Desain'),
    );
    expect(chip.selected, isTrue);
  });
}
