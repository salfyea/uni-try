import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/models/enums.dart';
import 'package:unitry/models/profile.dart';

import '../../support/app_harness.dart';
import '../../support/test_store.dart';

void main() {
  testWidgets('lists activities on the user campus', (tester) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/explore');
    expect(find.text('Gerakkan Robot Pertamamu'), findsOneWidget);
    expect(find.text('Lari Sore Saraga'), findsOneWidget);
  });

  testWidgets('kind filter narrows the list', (tester) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/explore');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Kumpul Rutin'));
    await tester.pumpAndSettle();
    expect(find.text('Lari Sore Saraga'), findsOneWidget);
    expect(find.text('Gerakkan Robot Pertamamu'), findsNothing);
  });

  testWidgets('search applies after the user stops typing', (tester) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/explore');
    await tester.enterText(find.byKey(const Key('search')), 'robot');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Gerakkan Robot Pertamamu'), findsOneWidget);
    expect(find.text('Lari Sore Saraga'), findsNothing);
  });

  testWidgets('another campus with no activities shows the empty state', (
    tester,
  ) async {
    const jatinangor = Profile(
      interests: ['desain'],
      goals: [],
      experienceLevel: ExperienceLevel.beginner,
      campus: Campus.jatinangor,
      maxDurationMin: 60,
      formatPrefs: [],
      slots: [Slot(weekday: 1, part: PartOfDay.sore)],
    );
    await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/explore',
      profile: jatinangor,
    );
    expect(find.text('Belum ada kegiatan untuk filter ini.'), findsOneWidget);
    expect(sampleProfile.campus, Campus.ganesha);
  });

  testWidgets('tapping an activity opens it', (tester) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/explore',
    );
    await tester.tap(find.text('Lari Sore Saraga'));
    await tester.pumpAndSettle();
    expect(h.location, '/activities/3');
  });
}
