import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/data/mock/mock_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('shifts every fixture time so the anchor becomes now', () async {
    final now = MockStore.anchor.add(const Duration(days: 2, hours: 3));
    final store = await MockStore.load(rootBundle, now: now);

    final s10 = (store.json('activities') as List).first['sessions'][0] as Map;
    expect(s10['starts_at'], '2026-12-05T12:00:00.000Z');
    final booking = (store.json('bookings') as List)[1] as Map;
    expect(booking['attended_at'], '2026-12-02T12:05:00.000Z');
    expect(booking['session']['ends_at'], '2026-12-02T12:30:00.000Z');
  });

  test('leaves non-time fields alone', () async {
    final store = await MockStore.load(rootBundle, now: MockStore.anchor);
    final s10 = (store.json('activities') as List).first['sessions'][0] as Map;
    expect(s10['location'], 'Labtek VIII');
    expect(store.json('profile'), isNull);
  });
}
