import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/data/persona_repository.dart';
import 'package:unitry/models/persona.dart';

import '../../support/app_harness.dart';
import '../../support/test_store.dart';

Future<FakePersonaRepository> withPersona() async {
  final repo = FakePersonaRepository(DiskBundle());
  await repo.create(
    version: 'v1',
    depth: PersonaDepth.quick,
    signals: const {},
    open: const {},
    useAi: false,
  );
  return repo;
}

Future<void> tapText(WidgetTester t, String text) async {
  await t.ensureVisible(find.text(text).first);
  await t.tap(find.text(text).first);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('without a persona the page invites Tri Quest', (tester) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/persona',
    );
    expect(find.textContaining('Belum ada persona kampus'), findsOneWidget);
    await tapText(tester, 'Mulai Tri Quest');
    expect(h.location, '/quest');
  });

  testWidgets('a persona can be read, matched, and deleted', (tester) async {
    final repo = await withPersona();
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/persona',
      override: (r, _) => r.copyWith(persona: repo),
    );
    expect(find.text('Penjaga Ritme'), findsOneWidget);
    expect(
      find.text('Bahan refleksi, bukan diagnosis psikologis.'),
      findsOneWidget,
    );

    await tapText(tester, 'Hapus hasilku');
    await tapText(tester, 'Hapus');
    expect(find.textContaining('Belum ada persona kampus'), findsOneWidget);
    expect(await repo.current(), isNull);
    expect(h.location, '/persona');
  });

  testWidgets('a match opens the activity', (tester) async {
    final repo = await withPersona();
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/persona',
      override: (r, _) => r.copyWith(persona: repo),
    );
    await tapText(tester, 'Sesuai minatmu di desain');
    expect(h.location, '/activities/2');
  });

  testWidgets('deepen runs the deep cards and returns to the persona', (
    tester,
  ) async {
    final repo = await withPersona();
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/persona',
      override: (r, _) => r.copyWith(persona: repo),
    );
    await tapText(tester, 'Perdalam persona');
    expect(find.text('Kartu 1 dari 6'), findsOneWidget);
    for (var i = 0; i < 6; i++) {
      await tester.tap(find.byKey(const Key('card-option-1')));
      await tester.pumpAndSettle();
    }
    await tapText(tester, 'Nanti saja');
    await tapText(tester, 'Kembali ke persona');
    expect(h.location, '/persona');
  });

  testWidgets('profile links to the persona', (tester) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/profile',
    );
    await tapText(tester, 'Persona kampus');
    expect(h.location, '/persona');
  });

  testWidgets('restarting Tri Quest from the profile opens it', (tester) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/profile',
    );
    await tapText(tester, 'Ulangi Tri Quest');
    expect(h.location, '/quest');
  });

  testWidgets('a finished trial class invites the persona', (tester) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/trial/4',
    );
    await tester.tap(find.byKey(const Key('trial-next')));
    await tester.pumpAndSettle();
    await tapText(tester, 'Lampu kos mati tepat saat pesan itu masuk.');
    await tester.tap(find.byKey(const Key('trial-next')));
    await tester.pumpAndSettle();
    await tapText(tester, 'Bikin jadwal harian');
    await tester.tap(find.byKey(const Key('trial-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('trial-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rating-3')));
    await tester.pumpAndSettle();
    await tapText(tester, 'Kenali persona kampusmu');
    expect(h.location, '/persona');
  });
}
