import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';

bool sendEnabled(WidgetTester t) =>
    t
        .widget<FilledButton>(find.widgetWithText(FilledButton, 'Kirim'))
        .onPressed !=
    null;

Future<void> tap(WidgetTester t, String text) async {
  await t.ensureVisible(find.text(text));
  await t.tap(find.text(text));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('a sprint reflection needs the clarity scale and a next step', (
    tester,
  ) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/reflect/21',
    );
    expect(sendEnabled(tester), isFalse);
    await tap(tester, '4');
    expect(sendEnabled(tester), isFalse);
    await tap(tester, 'Coba sesi lain dari mereka');
    await tester.enterText(find.byKey(const Key('note')), 'Seru dan santai');
    await tap(tester, 'Kirim');

    expect(find.text('Refleksi tersimpan'), findsOneWidget);
    expect(h.store.json('reflections'), [
      {
        'session_id': 21,
        'fit_clarity': 4,
        'note': 'Seru dan santai',
        'next_step': 'another_session',
      },
    ]);
  });

  testWidgets('choosing to join offers the official form when there is one', (
    tester,
  ) async {
    final opened = <Uri>[];
    await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/reflect/21',
      seed: (s) => ((s.json('providers') as List)[1] as Map)
        ..['join_url'] = 'https://example.com/oprec-desain'
        ..['oprec_until'] = '2026-12-31T00:00:00Z',
      openLink: (u) async {
        opened.add(u);
        return true;
      },
    );
    await tap(tester, '5');
    await tap(tester, 'Ingin bergabung');
    await tap(tester, 'Kirim');
    await tap(tester, 'Buka formulir resmi');
    expect(opened, [Uri.parse('https://example.com/oprec-desain')]);
  });

  testWidgets('a meetup reflection is short', (tester) async {
    await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/reflect/21',
      seed: (s) =>
          ((s.json('bookings') as List)[1] as Map)['activity']['kind'] =
              'meetup',
    );
    expect(find.text('1'), findsNothing);
    expect(find.text('Ingin bergabung'), findsNothing);
    await tap(tester, 'Mau datang lagi');
    expect(sendEnabled(tester), isTrue);
  });

  testWidgets('the server refusal is shown', (tester) async {
    await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/reflect/21',
      seed: (s) =>
          ((s.json('bookings') as List)[1] as Map)['attended_at'] = null,
    );
    await tap(tester, '3');
    await tap(tester, 'Belum tahu');
    await tap(tester, 'Kirim');
    expect(
      find.text('Refleksi hanya setelah hadir dan sesi selesai'),
      findsOneWidget,
    );
  });
}
