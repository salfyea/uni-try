import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';

Future<void> tapNav(WidgetTester t, String label) async {
  await t.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('bottom navigation switches between the five tabs', (
    tester,
  ) async {
    final h = await pumpApp(tester, auth: await signedIn());
    expect(find.byType(NavigationBar), findsOneWidget);
    for (final (label, path) in [
      ('Jelajah', '/explore'),
      ('Jadwal', '/schedule'),
      ('Passport', '/passport'),
      ('Profil', '/profile'),
      ('Beranda', '/home'),
    ]) {
      await tapNav(tester, label);
      expect(h.location, path, reason: label);
    }
  });

  testWidgets("home shows today's sessions including cancellations", (
    tester,
  ) async {
    await pumpApp(tester, auth: await signedIn());
    expect(find.text('Redesain Satu Layar Aplikasi Kampus'), findsOneWidget);
    expect(find.text('Dibatalkan: Hujan deras'), findsOneWidget);
  });

  testWidgets('home shows the top recommendations', (tester) async {
    final h = await pumpApp(tester, auth: await signedIn());
    await tester.scrollUntilVisible(find.text('Gerakkan Robot Pertamamu'), 200);
    expect(find.text('Gerakkan Robot Pertamamu'), findsOneWidget);
    await tester.tap(find.text('Lihat semua'));
    await tester.pumpAndSettle();
    expect(h.location, '/recommendations');
  });

  testWidgets('unread notifications show a badge and open a list', (
    tester,
  ) async {
    await pumpApp(tester, auth: await signedIn());
    expect(
      find.descendant(of: find.byType(Badge), matching: find.text('1')),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Notifikasi'));
    await tester.pumpAndSettle();
    expect(
      find.text('Lari Sore Saraga dibatalkan: Hujan deras'),
      findsOneWidget,
    );
  });

  testWidgets('the map placeholder leads to the list', (tester) async {
    final h = await pumpApp(tester, auth: await signedIn());
    await tester.tap(find.text('Lihat daftar kegiatan'));
    await tester.pumpAndSettle();
    expect(h.location, '/explore');
  });

  testWidgets('empty day says so', (tester) async {
    await pumpApp(
      tester,
      auth: await signedIn(),
      seed: (s) => s.put('bookings', []),
    );
    expect(find.text('Tidak ada kegiatan hari ini.'), findsOneWidget);
  });
}
