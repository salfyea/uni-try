import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/core/storage/local_store.dart';
import 'package:unitry/data/trial_repository.dart';

import '../../support/app_harness.dart';
import '../../support/test_store.dart';

void main() {
  testWidgets('home shows the next path step and opens the path', (
    tester,
  ) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      override: (r, _) => r.copyWith(
        trials: LocalTrialRepository(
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
        ),
      ),
    );
    expect(find.text('Langkah berikutnya'), findsOneWidget);
    expect(find.text('Gerakkan Robot Pertamamu'), findsWidgets);
    await tester.tap(find.text('Lihat jalurmu'));
    await tester.pumpAndSettle();
    expect(h.location, '/path');
  });

  testWidgets('home offers a trial class', (tester) async {
    final h = await pumpApp(tester, auth: await signedIn());
    await tester.ensureVisible(find.text('Coba kelas 5 menit'));
    await tester.tap(find.text('Coba kelas 5 menit'));
    await tester.pumpAndSettle();
    expect(h.location, '/trial');
  });

  testWidgets('a join reflection points to the path', (tester) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/reflect/21',
    );
    Future<void> tap(String text) async {
      await tester.ensureVisible(find.text(text).first);
      await tester.tap(find.text(text).first);
      await tester.pumpAndSettle();
    }

    await tap('5');
    await tap('Ingin bergabung');
    await tap('Kirim');
    await tap('Lihat jalurmu');
    expect(h.location, '/path');
  });
}
