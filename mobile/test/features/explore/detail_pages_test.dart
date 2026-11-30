import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';

void main() {
  group('activity page', () {
    testWidgets('shows practical info and seat status per session', (
      tester,
    ) async {
      await pumpApp(tester, auth: await signedIn(), initial: '/activities/1');
      expect(find.text('Gerakkan Robot Pertamamu'), findsOneWidget);
      expect(find.text('Gratis'), findsOneWidget);
      expect(find.text('Laptop'), findsOneWidget);
      expect(find.text('45 menit'), findsOneWidget);
      expect(find.text('Pemula'), findsOneWidget);
      expect(find.text('Sisa 2 kursi'), findsOneWidget);
      expect(find.text('Penuh'), findsOneWidget);
    });

    testWidgets('meetups show unlimited seats and cancellation reasons', (
      tester,
    ) async {
      await pumpApp(tester, auth: await signedIn(), initial: '/activities/3');
      expect(find.text('Tanpa batas kuota'), findsOneWidget);
      expect(find.text('Dibatalkan (Hujan deras)'), findsOneWidget);
      expect(find.text('Pakaian olahraga'), findsOneWidget);
    });

    testWidgets('opening the page logs one view', (tester) async {
      final h = await pumpApp(
        tester,
        auth: await signedIn(),
        initial: '/activities/1',
      );
      await tester.pump(const Duration(seconds: 1));
      expect(h.store.json('events'), [
        {'type': 'view_activity', 'activity_id': 1},
      ]);
    });

    testWidgets('report needs a reason and confirms when sent', (tester) async {
      final h = await pumpApp(
        tester,
        auth: await signedIn(),
        initial: '/activities/1',
      );
      await tester.tap(find.byTooltip('Laporkan'));
      await tester.pumpAndSettle();

      final send = find.widgetWithText(FilledButton, 'Kirim');
      expect(tester.widget<FilledButton>(send).onPressed, isNull);
      await tester.enterText(
        find.byKey(const Key('report-reason')),
        'Lokasi tidak ada',
      );
      await tester.pump();
      await tester.tap(send);
      await tester.pumpAndSettle();

      expect(find.text('Laporan terkirim'), findsOneWidget);
      expect(h.store.json('reports'), [
        {'activity_id': 1, 'reason': 'Lokasi tidak ada'},
      ]);
    });

    testWidgets('organizer name opens the organizer', (tester) async {
      final h = await pumpApp(
        tester,
        auth: await signedIn(),
        initial: '/activities/1',
      );
      await tester.tap(find.text('UKM Robotika (contoh)'));
      await tester.pumpAndSettle();
      expect(h.location, '/providers/1');
    });

    testWidgets('unknown activity shows not found', (tester) async {
      await pumpApp(tester, auth: await signedIn(), initial: '/activities/99');
      expect(find.text('Kegiatan tidak ditemukan'), findsOneWidget);
    });
  });

  group('organizer page', () {
    testWidgets('shows the oprec badge and opens the official form', (
      tester,
    ) async {
      final opened = <Uri>[];
      await pumpApp(
        tester,
        auth: await signedIn(),
        initial: '/providers/1',
        openLink: (uri) async {
          opened.add(uri);
          return true;
        },
      );
      expect(find.text('Oprec dibuka s.d. Min, 20 Des'), findsOneWidget);
      await tester.tap(find.text('Buka formulir resmi'));
      expect(opened, [Uri.parse('https://example.com/oprec-robotika')]);
      expect(find.text('Gerakkan Robot Pertamamu'), findsOneWidget);
    });

    testWidgets('no badge when recruitment is not open', (tester) async {
      await pumpApp(tester, auth: await signedIn(), initial: '/providers/2');
      expect(find.textContaining('Oprec dibuka'), findsNothing);
      expect(find.text('Buka formulir resmi'), findsNothing);
    });

    testWidgets('a non-web join link is never offered', (tester) async {
      await pumpApp(
        tester,
        auth: await signedIn(),
        initial: '/providers/1',
        seed: (s) => ((s.json('providers') as List).first as Map)['join_url'] =
            'intent://evil#Intent;end',
      );
      expect(find.text('Oprec dibuka s.d. Min, 20 Des'), findsOneWidget);
      expect(find.text('Buka formulir resmi'), findsNothing);
    });
  });
}
