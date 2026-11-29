import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';

bool nextEnabled(WidgetTester t) =>
    t.widget<FilledButton>(find.byKey(const Key('trial-next'))).onPressed !=
    null;

Future<void> next(WidgetTester t) async {
  await t.tap(find.byKey(const Key('trial-next')));
  await t.pumpAndSettle();
}

Future<void> tapText(WidgetTester t, String text) async {
  await t.ensureVisible(find.text(text).first);
  await t.tap(find.text(text).first);
  await t.pumpAndSettle();
}

Future<void> skip(WidgetTester t) async {
  await t.tap(find.byKey(const Key('trial-skip')));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('the list shows the four pilot classes', (tester) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/trial');
    for (final title in [
      'Kenalan dengan UI/UX',
      'Logika robot: bantu Tri sampai bendera',
      'Data itu seru: tebak polanya',
      'Cerita dan karya',
    ]) {
      expect(find.text(title), findsOneWidget);
    }
  });

  testWidgets('the list filters by tag', (tester) async {
    await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/trial?tag=robotika',
    );
    expect(find.text('Logika robot: bantu Tri sampai bendera'), findsOneWidget);
    expect(find.text('Cerita dan karya'), findsNothing);
  });

  testWidgets('a choice needs an answer, then explains without judging', (
    tester,
  ) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/trial/1');
    expect(find.textContaining('UI itu tampilan'), findsOneWidget);
    await next(tester);

    expect(nextEnabled(tester), isFalse);
    await tapText(tester, 'Layar A');
    expect(find.textContaining('satu tombol utama'), findsOneWidget);
    expect(find.textContaining('salah'), findsNothing);
    expect(nextEnabled(tester), isTrue);
  });

  testWidgets('finishing a class saves the rating and scenario signals', (
    tester,
  ) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/trial/1',
    );
    await next(tester);
    await tapText(tester, 'Layar B');
    await next(tester);
    await tapText(tester, 'Gelap tegas');
    await next(tester);
    await tapText(tester, 'Minta tiga orang lain mencobanya');
    await next(tester);
    await tester.enterText(find.byType(TextField), 'Mau coba lagi');
    await next(tester); // refleksi opsional

    expect(find.text('Seberapa seru kelas ini?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('rating-4')));
    await tester.pumpAndSettle();
    expect(find.text('Tersimpan di Passport'), findsOneWidget);

    final attempt = (await h.repos.trials.attempts()).single;
    expect((attempt.lessonId, attempt.rating), (1, 4));
    expect(attempt.signals, ['eksperimen']);
    expect(attempt.note, 'Mau coba lagi');

    await tapText(tester, 'Pesan sesi offline');
    expect(h.location, '/activities/2');
  });

  testWidgets('Tri Code runs the program and only a win unlocks next', (
    tester,
  ) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/trial/2');
    await next(tester);

    final maju = find.byKey(const Key('block-maju'));
    await tester.tap(maju);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tricode-run')));
    await tester.pumpAndSettle();
    expect(find.text('Tri belum sampai bendera'), findsOneWidget);
    expect(nextEnabled(tester), isFalse);

    await tester.tap(find.byKey(const Key('tricode-reset')));
    await tester.pumpAndSettle();
    for (var i = 0; i < 5; i++) {
      await tester.tap(maju);
      await tester.pumpAndSettle();
    }
    expect(find.byType(InputChip), findsNWidgets(4));

    await tester.tap(find.byType(InputChip).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tricode-run')));
    await tester.pumpAndSettle();
    expect(find.text('Tri sampai bendera!'), findsOneWidget);
    expect(nextEnabled(tester), isTrue);
  });

  testWidgets('fix the code by tapping the wrong line', (tester) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/trial/2');
    await next(tester);
    for (var i = 0; i < 4; i++) {
      await skip(tester);
    }
    await tapText(tester, 'maju');
    expect(find.text('Belum, coba baris lain.'), findsOneWidget);
    await tapText(tester, 'belok kiri');
    expect(find.textContaining('perlu belok kanan'), findsOneWidget);
    expect(nextEnabled(tester), isTrue);
  });

  testWidgets('predict shows the answer kindly', (tester) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/trial/3');
    await next(tester);
    await tapText(tester, '9');
    expect(find.text('Hampir! Jawabannya 10.'), findsOneWidget);
    expect(find.text('Polanya selalu bertambah 2.'), findsOneWidget);
    expect(nextEnabled(tester), isTrue);
  });

  testWidgets('a class without a linked session points to explore', (
    tester,
  ) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/trial/4',
    );
    await next(tester);
    await tapText(tester, 'Lampu kos mati tepat saat pesan itu masuk.');
    await next(tester);
    await tapText(tester, 'Bikin jadwal harian');
    await next(tester);
    await next(tester);
    await tester.tap(find.byKey(const Key('rating-5')));
    await tester.pumpAndSettle();
    await tapText(tester, 'Jelajah kegiatan');
    expect(h.location, '/explore');
  });

  testWidgets('an unknown class says so', (tester) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/trial/99');
    expect(find.text('Kelas tidak ditemukan'), findsOneWidget);
  });
}
