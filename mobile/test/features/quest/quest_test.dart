import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/app.dart';
import 'package:unitry/core/api/api_exception.dart';
import 'package:unitry/core/storage/local_store.dart';
import 'package:unitry/data/persona_repository.dart';
import 'package:unitry/data/profile_repository.dart';
import 'package:unitry/features/matchmaker/profile_controller.dart';
import 'package:unitry/features/quest/quest_controller.dart';
import 'package:unitry/models/persona.dart';

import '../../support/app_harness.dart';
import '../../support/test_store.dart';

Future<void> tapText(WidgetTester t, String text) async {
  await t.ensureVisible(find.text(text).first);
  await t.tap(find.text(text).first);
  await t.pumpAndSettle();
}

Future<void> next(WidgetTester t) async {
  await t.tap(find.byKey(const Key('quest-next')));
  await t.pumpAndSettle();
}

bool nextEnabled(WidgetTester t) =>
    t.widget<FilledButton>(find.byKey(const Key('quest-next'))).onPressed !=
    null;

/// Menjalankan Tri Quest dari Sapa sampai layar consent.
Future<void> toConsent(WidgetTester tester) async {
  await tester.enterText(find.byKey(const Key('quest-nickname')), 'Fredo');
  await tester.pump();
  await next(tester);
  await tapText(tester, 'Desain');
  await tapText(tester, 'Cari teman proyek');
  await next(tester);
  await tapText(tester, 'Lewati langkah ini');
  for (var i = 0; i < 6; i++) {
    await tester.tap(find.byKey(const Key('card-option-0')));
    await tester.pumpAndSettle();
  }
  await next(tester); // kampus
  await next(tester); // pengalaman
  expect(nextEnabled(tester), isFalse);
  await tapText(tester, 'Sel · sore');
  await next(tester); // jadwal
  await next(tester); // format
  await next(tester); // durasi, profil disimpan
}

class _Limited extends FakePersonaRepository {
  _Limited() : super(DiskBundle());
  @override
  Future<Persona> create({
    required String version,
    required PersonaDepth depth,
    required Map<String, int> signals,
    required Map<String, String> open,
    required bool useAi,
  }) async => throw const ApiException(
    'Batas harian tercapai. Coba lagi besok.',
    status: 429,
  );
}

void main() {
  testWidgets('a new user starts with Tri Quest and can skip to the old quiz', (
    tester,
  ) async {
    final h = await pumpApp(tester, auth: await signedIn(), profile: null);
    expect(h.location, '/quest');
    await tapText(tester, 'Lewati dulu');
    expect(h.location, '/quiz');
  });

  testWidgets('bubbles allow at most four interests', (tester) async {
    await pumpApp(tester, auth: await signedIn(), profile: null);
    await tester.enterText(find.byKey(const Key('quest-nickname')), 'Fredo');
    await tester.pump();
    await next(tester);
    for (final t in ['Robotika', 'AI & Data', 'Desain', 'Olahraga', 'Seni']) {
      await tapText(tester, t);
    }
    final chosen = tester
        .widgetList<FilterChip>(find.byType(FilterChip))
        .where((c) => c.selected);
    expect(chosen, hasLength(4));
  });

  testWidgets(
    'the full quest saves the profile before AI and reveals a fallback persona',
    (tester) async {
      final h = await pumpApp(tester, auth: await signedIn(), profile: null);
      await toConsent(tester);
      expect(h.store.json('profile'), isNotNull);
      expect(find.text('Setuju'), findsOneWidget);
      await tapText(tester, 'Nanti saja');

      expect(find.text('Penjaga Ritme'), findsOneWidget);
      expect(
        find.text('Bahan refleksi, bukan diagnosis psikologis.'),
        findsOneWidget,
      );
      expect(find.textContaining('berbasis aturan'), findsOneWidget);
      expect(find.text('Gerakkan Robot Pertamamu'), findsOneWidget);
      await tapText(tester, 'Ke Beranda');
      expect(h.location, '/home');
    },
  );

  testWidgets('agreeing to AI gives an AI persona without the fallback label', (
    tester,
  ) async {
    await pumpApp(tester, auth: await signedIn(), profile: null);
    await toConsent(tester);
    await tapText(tester, 'Setuju');
    expect(find.text('Penjaga Ritme'), findsOneWidget);
    expect(find.textContaining('berbasis aturan'), findsNothing);
  });

  testWidgets('the progress track names the step and Tri celebrates the end', (
    tester,
  ) async {
    await pumpApp(tester, auth: await signedIn(), profile: null);
    expect(find.text('Langkah 1 dari 8'), findsOneWidget);
    expect(find.text('Kenalan'), findsOneWidget);
    await toConsent(tester);
    expect(find.text('Langkah 6 dari 8'), findsOneWidget);
    await tapText(tester, 'Setuju');
    expect(find.text('Langkah 8 dari 8'), findsOneWidget);
    expect(find.textContaining('persona pertamamu'), findsOneWidget);
  });

  testWidgets('a daily limit is explained with a way out', (tester) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      profile: null,
      override: (r, _) => r.copyWith(persona: _Limited()),
    );
    await toConsent(tester);
    await tapText(tester, 'Nanti saja');
    expect(
      find.text('Batas harian tercapai. Coba lagi besok.'),
      findsOneWidget,
    );
    await tapText(tester, 'Ke Beranda');
    expect(h.location, '/home');
  });

  test('progress survives closing the app', () async {
    final local = MemoryLocalStore();
    final store = await testStore();
    final repos = mockRepositories(store, bundle: DiskBundle(), local: local);
    QuestController make() => QuestController(
      repos: repos,
      profile: ProfileController(FakeProfileRepository(store)),
      local: local,
    );
    final first = make();
    await first.restore();
    first.nickname = 'Fredo';
    first.toggleInterest('desain');
    await first.next();

    final again = make();
    await again.restore();
    expect((again.step, again.nickname), (QuestStep.bubbles, 'Fredo'));
    expect(again.interests, ['desain']);
  });
}
