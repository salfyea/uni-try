import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';

Future<void> tell(WidgetTester t, String story) async {
  await t.enterText(find.byKey(const Key('story-input')), story);
  await t.tap(find.byKey(const Key('story-go')));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('Beranda membuka halaman cerita', (tester) async {
    final h = await pumpApp(tester, auth: await signedIn());
    await tester.ensureVisible(find.text('Ceritakan maumu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ceritakan maumu'));
    await tester.pumpAndSettle();
    expect(h.location, '/story');
    expect(find.textContaining('tidak dikirim ke mana pun'), findsOneWidget);
  });

  testWidgets('cerita menghasilkan kegiatan dan unit dengan alasannya', (
    tester,
  ) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/story');
    await tell(tester, 'pengen coba robot yang santai');
    expect(find.text('Gerakkan Robot Pertamamu'), findsOneWidget);
    expect(find.textContaining('“robot”'), findsWidgets);
    expect(find.textContaining('level pemula'), findsWidgets);
    expect(find.textContaining('pilihan untukmu'), findsOneWidget);
  });

  testWidgets('contoh cerita mengisi kolom dan bisa langsung dicari', (
    tester,
  ) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/story');
    await tester.tap(find.byKey(const Key('example-0')));
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(
      find.byKey(const Key('story-input')),
    );
    expect(field.controller!.text, contains('drone'));
    await tester.tap(find.byKey(const Key('story-go')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Belum ada yang cocok'), findsNothing);
    expect(find.text('Gerakkan Robot Pertamamu'), findsOneWidget);
  });

  testWidgets(
    'tidak ada yang cocok: pesan ramah dan usulan topik yang bisa diketuk',
    (tester) async {
      await pumpApp(tester, auth: await signedIn(), initial: '/story');
      await tell(tester, 'zzzz qqqq');
      expect(find.textContaining('Belum ada yang cocok'), findsOneWidget);
      await tester.tap(find.widgetWithText(ActionChip, 'olahraga'));
      await tester.pumpAndSettle();
      expect(find.text('Lari Sore Saraga'), findsOneWidget);
    },
  );

  testWidgets(
    'cerita kosong atau hanya kata sambung tidak menimbulkan kesalahan',
    (tester) async {
      await pumpApp(tester, auth: await signedIn(), initial: '/story');
      await tell(tester, '');
      expect(find.textContaining('Belum ada yang cocok'), findsOneWidget);
      await tell(tester, 'aku mau yang dan di');
      expect(find.textContaining('Belum ada yang cocok'), findsOneWidget);
    },
  );

  testWidgets('mengetuk kegiatan membuka halamannya', (tester) async {
    final h = await pumpApp(tester, auth: await signedIn(), initial: '/story');
    await tell(tester, 'robot');
    await tester.tap(find.text('Gerakkan Robot Pertamamu'));
    await tester.pumpAndSettle();
    expect(h.location, '/activities/1');
  });

  testWidgets('mengetuk unit membuka rincian dan cara bergabung', (
    tester,
  ) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/story');
    await tell(tester, 'agama Buddha');
    await tester.tap(find.textContaining('Dhammañano').first);
    await tester.pumpAndSettle();
    expect(find.text('Cara bergabung'), findsOneWidget);
  });

  testWidgets('cerita sangat panjang dipotong oleh kolomnya', (tester) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/story');
    await tester.enterText(
      find.byKey(const Key('story-input')),
      'robot ' * 500,
    );
    final field = tester.widget<TextField>(
      find.byKey(const Key('story-input')),
    );
    expect(field.maxLength, 400);
    expect(field.controller!.text.length, lessThanOrEqualTo(400));
  });
}
