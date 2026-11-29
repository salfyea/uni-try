import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';

void main() {
  testWidgets('appearance and privacy remain usable when tags fail', (
    tester,
  ) async {
    await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/profile',
      seed: (store) => store.put('tags', null),
    );
    tester.view.physicalSize = const Size(320, 640);
    await tester.pumpAndSettle();
    expect(find.text('Coba lagi'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Malam').hitTestable(), 120);
    await tester.tap(find.text('Malam'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Malam'))
          .selected,
      isTrue,
    );
    await tester.scrollUntilVisible(find.text('Hapus akun').hitTestable(), 120);
    await tester.tap(find.text('Hapus akun'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus permanen'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('summarises the saved preferences', (tester) async {
    // Layar tinggi supaya seluruh ringkasan terbangun tanpa menggulir.
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(tester, auth: await signedIn(), initial: '/profile');
    expect(find.text('Desain'), findsOneWidget);
    expect(find.text('Cari teman proyek'), findsOneWidget);
    expect(find.text('Ganesha'), findsOneWidget);
    expect(find.text('Pemula'), findsOneWidget);
    expect(find.text('60 menit'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Sel · sore'), 200);
    expect(find.text('Sel · sore'), findsOneWidget);
  });

  testWidgets('edit opens the quiz with the old answers', (tester) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/profile',
    );
    await tester.tap(find.text('Ubah preferensi'));
    await tester.pumpAndSettle();
    expect(h.location, '/quiz');
    expect(
      tester
          .widget<FilterChip>(find.widgetWithText(FilterChip, 'Desain'))
          .selected,
      isTrue,
    );
  });

  testWidgets('sign out returns to login', (tester) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/profile',
    );
    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    expect(h.location, '/login');
  });
}
