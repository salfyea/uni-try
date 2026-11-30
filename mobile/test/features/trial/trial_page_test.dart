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

Future<void> tapMock(WidgetTester t, String id) async {
  await t.tap(find.byKey(Key('mock-$id')));
  await t.pumpAndSettle();
}

Future<void> darken(WidgetTester t) async {
  await t.drag(find.byKey(const Key('stage-contrast')), const Offset(500, 0));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('the list shows the four pilot classes', (tester) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/trial');
    for (final title in [
      'Kenalan dengan UI/UX',
      'Logika robot, bantu Tri sampai bendera',
      'Data itu seru, yuk tebak polanya',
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
    expect(find.text('Logika robot, bantu Tri sampai bendera'), findsOneWidget);
    expect(find.text('Cerita dan karya'), findsNothing);
  });

  testWidgets('each interactive step unlocks only after the user does it', (
    tester,
  ) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/trial/1');
    expect(find.text('Langkah 1 dari 8 · Masalah'), findsOneWidget);
    expect(find.text('3 dari 10 orang berhasil daftar'), findsOneWidget);
    expect(find.text('Lanjut ke Rapikan'), findsOneWidget);
    await next(tester);

    expect(nextEnabled(tester), isFalse);
    await tapMock(tester, 'jadwal');
    expect(find.textContaining('Biarkan, ya'), findsOneWidget);
    for (final id in ['survei', 'promo', 'sejarah', 'medsos']) {
      await tapMock(tester, id);
    }
    expect(find.byKey(const Key('mock-promo')), findsNothing);
    expect(find.text('+ Iklan kaos hilang'), findsOneWidget);
    expect(find.text('5 dari 10 orang berhasil daftar'), findsOneWidget);
    await next(tester);

    await tapMock(tester, 'bagikan');
    expect(find.textContaining('Coba lagi'), findsOneWidget);
    expect(nextEnabled(tester), isFalse);
    await tapMock(tester, 'daftar');
    expect(find.text('7 dari 10 orang berhasil daftar'), findsOneWidget);
    await next(tester);

    expect(nextEnabled(tester), isFalse);
    await darken(tester);
    expect(find.textContaining('Sudah lewat batas nyaman'), findsOneWidget);
    expect(find.text('9 dari 10 orang berhasil daftar'), findsOneWidget);
    await next(tester);

    expect(nextEnabled(tester), isFalse);
    await tester.tap(find.byKey(const Key('stage-sun')));
    await tester.pumpAndSettle();
    expect(find.textContaining('(simulasi)'), findsOneWidget);
    await next(tester);

    expect(find.text('Sebelum'), findsOneWidget);
    expect(find.text('Buatanmu'), findsOneWidget);
    expect(find.text('3 dari 10 berhasil'), findsOneWidget);
    expect(find.text('9 dari 10 berhasil'), findsOneWidget);
    expect(find.byIcon(Icons.check_box), findsNWidgets(3));
    expect(nextEnabled(tester), isTrue);
  });

  testWidgets('an interactive step can be reset or skipped', (tester) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/trial/1');
    await next(tester);
    await tapMock(tester, 'promo');
    expect(find.byKey(const Key('mock-promo')), findsNothing);
    await tester.tap(find.byKey(const Key('stage-reset')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('mock-promo')), findsOneWidget);

    for (var i = 0; i < 4; i++) {
      await skip(tester);
    }
    expect(find.byIcon(Icons.check_box_outline_blank), findsNWidgets(3));
  });

  for (final (name, size, brightness) in [
    ('a small phone', const Size(320, 640), Brightness.light),
    ('a desktop window at night', const Size(1280, 720), Brightness.dark),
  ]) {
    testWidgets('every step of the UI class fits on $name', (tester) async {
      await pumpApp(tester, auth: await signedIn(), initial: '/trial/1');
      tester.view.physicalSize = size;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await tester.pumpAndSettle();
      await next(tester);
      for (var i = 0; i < 4; i++) {
        await skip(tester);
      }
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pumpAndSettle();
      await next(tester);
      // Langkah baru mulai dari atas, bukan dari posisi gulir sebelumnya.
      expect(find.text('Langkah 7 dari 8 · Cerita'), findsOneWidget);
      expect(find.textContaining('desainmu'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('finishing a class saves the rating and scenario signals', (
    tester,
  ) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/trial/1',
    );
    await next(tester);
    for (var i = 0; i < 4; i++) {
      await skip(tester);
    }
    await next(tester); // hasil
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

  testWidgets('a choice explains without judging or inventing votes', (
    tester,
  ) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/trial/4');
    await next(tester);
    expect(nextEnabled(tester), isFalse);
    await tapText(tester, 'Hari itu cerah.');
    expect(find.textContaining('Saran kami'), findsOneWidget);
    expect(find.textContaining('Banyak orang'), findsNothing);
    expect(find.textContaining('salah'), findsNothing);
    expect(nextEnabled(tester), isTrue);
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

  testWidgets('Tri Code shows capacity, undo, stars and a win card', (
    tester,
  ) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/trial/2');
    await next(tester);

    expect(find.byKey(const Key('tricode-count')), findsOneWidget);
    expect(find.text('0/4'), findsOneWidget);
    final maju = find.byKey(const Key('block-maju'));
    await tester.tap(maju);
    await tester.tap(maju);
    await tester.pumpAndSettle();
    expect(find.text('2/4'), findsOneWidget);
    await tester.tap(find.byKey(const Key('tricode-undo')));
    await tester.pumpAndSettle();
    expect(find.text('1/4'), findsOneWidget);

    await tester.tap(maju);
    await tester.tap(maju);
    await tester.tap(maju);
    await tester.pumpAndSettle();
    expect(find.text('4/4'), findsOneWidget);
    await tester.tap(find.byKey(const Key('tricode-run')));
    await tester.pumpAndSettle();
    // Solusinya tiga blok, jadi empat blok memberi dua bintang.
    expect(find.byKey(const Key('tricode-win')), findsOneWidget);
    expect(find.text('Tri sampai bendera!'), findsOneWidget);
    expect(find.textContaining('bintang penuh'), findsOneWidget);
  });

  testWidgets('Tri Code gives three stars for the shortest program', (
    tester,
  ) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/trial/2');
    await next(tester);
    final maju = find.byKey(const Key('block-maju'));
    for (var i = 0; i < 3; i++) {
      await tester.tap(maju);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const Key('tricode-run')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Sempurna'), findsOneWidget);
  });

  testWidgets('Tri Code points at the block that stopped Tri', (tester) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/trial/2');
    await next(tester);
    await tester.tap(find.byKey(const Key('block-maju')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tricode-run')));
    await tester.pumpAndSettle();
    expect(find.text('Tri belum sampai bendera'), findsOneWidget);
    expect(find.textContaining('Tambahkan blok lagi'), findsOneWidget);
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
