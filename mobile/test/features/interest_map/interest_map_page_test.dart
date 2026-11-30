import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/models/enums.dart';
import 'package:unitry/models/profile.dart';

import '../../support/app_harness.dart';

const robotFan = Profile(
  interests: ['robotika', 'olahraga'],
  goals: ['cari-teman'],
  experienceLevel: ExperienceLevel.beginner,
  campus: Campus.ganesha,
  maxDurationMin: 60,
  formatPrefs: [FormatPref.smallGroup],
  slots: [Slot(weekday: 1, part: PartOfDay.sore)],
);

String detail(WidgetTester t) =>
    t.widget<Text>(find.byKey(const Key('map-detail'))).data!;

void main() {
  testWidgets('Beranda membuka Peta Minat', (tester) async {
    final h = await pumpApp(tester, auth: await signedIn());
    await tester.ensureVisible(find.text('Lihat yang cocok'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lihat yang cocok'));
    await tester.pumpAndSettle();
    expect(h.location, '/map');
  });

  testWidgets('petanya berisi kamu, minat, tujuan, dan kegiatan yang cocok', (
    tester,
  ) async {
    await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/map',
      profile: robotFan,
    );
    for (final id in [
      'me',
      'interest-robotika',
      'interest-olahraga',
      'goal-cari-teman',
      'activity-1',
      'activity-3',
    ]) {
      expect(find.byKey(Key('map-$id')), findsOneWidget, reason: id);
    }
    expect(detail(tester), contains('Kamu di tengah'));
  });

  testWidgets('mengetuk kegiatan menjelaskan kenapa ia muncul', (tester) async {
    await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/map',
      profile: robotFan,
    );
    await tester.tap(find.byKey(const Key('map-activity-1')));
    await tester.pumpAndSettle();
    expect(detail(tester), contains('Sesuai minatmu di Robotika'));
    expect(find.byKey(const Key('map-open')), findsOneWidget);
  });

  testWidgets('mengetuk minat menyebut kegiatan yang cocok dengannya', (
    tester,
  ) async {
    await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/map',
      profile: robotFan,
    );
    await tester.tap(find.byKey(const Key('map-interest-robotika')));
    await tester.pumpAndSettle();
    expect(detail(tester), contains('1 kegiatan cocok'));
    expect(detail(tester), contains('Gerakkan Robot Pertamamu'));
    // Minat tidak punya kegiatan sendiri, jadi tidak ada tombol buka.
    expect(find.byKey(const Key('map-open')), findsNothing);
  });

  testWidgets('tujuan terhubung lewat alasan rekomendasi', (tester) async {
    await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/map',
      profile: robotFan,
    );
    await tester.tap(find.byKey(const Key('map-goal-cari-teman')));
    await tester.pumpAndSettle();
    expect(detail(tester), contains('Lari Sore Saraga'));
  });

  testWidgets('mengetuk sesi lalu tombolnya membuka kegiatan', (tester) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/map',
      profile: robotFan,
    );
    final session = find.byWidgetPredicate(
      (w) => w.key is Key && '${w.key}'.contains("map-session-"),
    );
    expect(session, findsWidgets);
    await tester.tap(session.first);
    await tester.pumpAndSettle();
    expect(detail(tester), contains('WIB'));
    await tester.tap(find.byKey(const Key('map-open')));
    await tester.pumpAndSettle();
    expect(h.location, startsWith('/activities/'));
  });

  testWidgets(
    'tanpa rekomendasi petanya tetap tampil dan menawarkan ubah preferensi',
    (tester) async {
      await pumpApp(
        tester,
        auth: await signedIn(),
        initial: '/map',
        profile: robotFan,
        seed: (s) => s.put('recommendations', []),
      );
      expect(find.byKey(const Key('map-interest-robotika')), findsOneWidget);
      expect(
        find.textContaining('Belum ada kegiatan yang cocok'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(OutlinedButton, 'Ubah preferensi'),
        findsOneWidget,
      );
    },
  );
}
