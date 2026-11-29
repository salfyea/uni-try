import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/core/storage/local_store.dart';
import 'package:unitry/data/trial_repository.dart';

import '../../support/app_harness.dart';
import '../../support/test_store.dart';

void main() {
  testWidgets('finished trial classes appear in the passport', (tester) async {
    final local = MemoryLocalStore({
      'trial_attempts': jsonEncode([
        {
          'lesson_id': 2,
          'finished_at': '2026-12-01T08:00:00Z',
          'rating': 5,
          'signals': [],
        },
      ]),
    });
    await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/passport',
      override: (r, _) =>
          r.copyWith(trials: LocalTrialRepository(DiskBundle(), local)),
    );
    await tester.scrollUntilVisible(
      find.text('Logika robot: bantu Tri sampai bendera'),
      300,
    );
    expect(find.text('1 kelas dicoba'), findsOneWidget);
  });
}
