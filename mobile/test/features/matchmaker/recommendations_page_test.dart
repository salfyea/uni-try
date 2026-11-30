import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/core/api/api_exception.dart';
import 'package:unitry/data/recommendation_repository.dart';
import 'package:unitry/models/recommendation.dart';

import '../../support/app_harness.dart';

class _FlakyRecs implements RecommendationRepository {
  _FlakyRecs(this._inner);
  final RecommendationRepository _inner;
  int calls = 0;

  @override
  Future<List<Recommendation>> fetch() async {
    if (calls++ == 0) {
      throw const ApiException('Server sedang bangun, coba lagi.');
    }
    return _inner.fetch();
  }
}

void main() {
  testWidgets('shows each recommendation with WIB time and its reasons', (
    tester,
  ) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/recommendations');

    expect(find.text('Gerakkan Robot Pertamamu'), findsOneWidget);
    expect(find.text('Kam, 3 Des · 16.00–16.45 WIB'), findsOneWidget);
    expect(find.text('Sesuai minatmu di Robotika'), findsOneWidget);
    expect(find.text('Cuma 45 menit'), findsOneWidget);
  });

  testWidgets('shows at most two reasons', (tester) async {
    await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/recommendations',
      seed: (s) =>
          ((s.json('recommendations') as List).first as Map)['reasons'] = [
            'A',
            'B',
            'C',
          ],
    );
    expect(find.text('A'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
    expect(find.text('C'), findsNothing);
  });

  testWidgets('empty list offers to change preferences', (tester) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/recommendations',
      seed: (s) => s.put('recommendations', []),
    );
    expect(
      find.text('Belum ada kegiatan yang cocok. Coba ubah preferensi.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Ubah preferensi'));
    await tester.pumpAndSettle();
    expect(h.location, '/quiz');
  });

  testWidgets('a failed load can be retried', (tester) async {
    late _FlakyRecs flaky;
    await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/recommendations',
      override: (r, store) =>
          r.copyWith(recommendations: flaky = _FlakyRecs(r.recommendations)),
    );
    expect(find.text('Server sedang bangun, coba lagi.'), findsOneWidget);

    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Gerakkan Robot Pertamamu'), findsOneWidget);
    expect(flaky.calls, 2);
  });

  testWidgets('tapping a recommendation opens its activity', (tester) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/recommendations',
    );
    await tester.tap(find.text('Gerakkan Robot Pertamamu'));
    await tester.pumpAndSettle();
    expect(h.location, '/activities/1');
  });
}
