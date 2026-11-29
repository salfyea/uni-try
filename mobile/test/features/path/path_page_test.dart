import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/core/storage/local_store.dart';
import 'package:unitry/data/path_repository.dart';
import 'package:unitry/data/trial_repository.dart';
import 'package:unitry/models/path_plan.dart';

import '../../support/app_harness.dart';
import '../../support/test_store.dart';

LocalTrialRepository triedRobotics() => LocalTrialRepository(
  DiskBundle(),
  MemoryLocalStore({
    'trial_attempts': jsonEncode([
      {
        'lesson_id': 2,
        'finished_at': '2026-12-01T08:00:00Z',
        'rating': 5,
        'signals': [],
      },
    ]),
  }),
);

class _Fixed extends FakePathRepository {
  _Fixed(this.plan) : super(DiskBundle());
  final PathPlan plan;
  @override
  Future<PathPlan?> current() async => plan;
}

Future<PathPlan> mockPlan(
  String Function(String) edit, {
  bool fromCache = false,
}) async => PathPlan.fromJson(
  jsonDecode(edit(await DiskBundle().loadString('assets/mock/path.json'))),
  fromCache: fromCache,
);

Future<void> tapText(WidgetTester t, String text) async {
  await t.ensureVisible(find.text(text).first);
  await t.tap(find.text(text).first);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('a new user starts here and is invited to try a class', (
    tester,
  ) async {
    final h = await pumpApp(tester, auth: await signedIn(), initial: '/path');
    expect(find.text('Mulai dari sini'), findsOneWidget);
    expect(find.text('Coba satu kelas singkat dulu'), findsOneWidget);
    await tapText(tester, 'Coba sekarang');
    expect(h.location, '/trial');
  });

  testWidgets('history gives three stages with reliability labels', (
    tester,
  ) async {
    await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/path',
      override: (r, _) => r.copyWith(trials: triedRobotics()),
    );
    for (final t in ['Sekarang', 'Semester ini', 'Tahun depan']) {
      expect(find.text(t), findsOneWidget);
    }
    expect(find.text('Terverifikasi'), findsNWidgets(2));
    expect(find.text('Perlu konfirmasi'), findsNWidgets(2));
    expect(find.textContaining('aturan sederhana'), findsOneWidget);
    expect(find.text('1 sesi robotika di Passport'), findsOneWidget);
  });

  testWidgets('steps can be saved and dismissed', (tester) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/path',
      override: (r, _) => r.copyWith(trials: triedRobotics()),
    );
    await tester.tap(find.byKey(const Key('save-u-org-1')));
    await tester.pumpAndSettle();
    expect(find.text('Tersimpan'), findsOneWidget);
    await tester.tap(
      find.byKey(const Key('dismiss-c-panitia-mechanical-festival-2025')),
    );
    await tester.pumpAndSettle();
    final plan = await h.repos.paths.current();
    expect(
      plan!.allSteps.firstWhere((s) => s.key == 'u-org-1').state,
      PathStepState.saved,
    );
    expect(
      plan.allSteps.firstWhere((s) => s.key.startsWith('c-')).state,
      PathStepState.dismissed,
    );
  });

  testWidgets('each step kind opens the right place', (tester) async {
    final opened = <Uri>[];
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/path',
      override: (r, _) => r.copyWith(trials: triedRobotics()),
      openLink: (u) async {
        opened.add(u);
        return true;
      },
    );
    await tester.tap(find.byKey(const Key('calendar-u-org-1')));
    expect(opened.single.host, 'calendar.google.com');
    await tester.tap(find.byKey(const Key('open-s-10')));
    await tester.pumpAndSettle();
    expect(h.location, '/activities/1');
  });

  testWidgets('a past deadline is marked and loses the calendar button', (
    tester,
  ) async {
    final plan = await mockPlan(
      (s) => s.replaceFirst('2026-12-20T16:59:59Z', '2026-11-20T16:59:59Z'),
    );
    await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/path',
      override: (r, _) => r.copyWith(paths: _Fixed(plan)),
    );
    expect(find.text('Lewat tenggat'), findsOneWidget);
    expect(find.byKey(const Key('calendar-u-org-1')), findsNothing);
  });

  testWidgets('offline shows the last saved path with a clear note', (
    tester,
  ) async {
    final plan = await mockPlan((s) => s, fromCache: true);
    await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/path',
      override: (r, _) => r.copyWith(paths: _Fixed(plan)),
    );
    expect(
      find.textContaining('Jalur terakhir yang tersimpan'),
      findsOneWidget,
    );
  });
}
