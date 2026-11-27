import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:unitry/core/api/api_client.dart';
import 'package:unitry/core/api/api_exception.dart';
import 'package:unitry/data/booking_repository.dart';
import 'package:unitry/data/mock/mock_store.dart';
import 'package:unitry/models/enums.dart';

import '../support/fixtures.dart';
import '../support/test_store.dart';

Matcher apiError(int status, String message) => throwsA(
  isA<ApiException>()
      .having((e) => e.status, 'status', status)
      .having((e) => e.message, 'message', message),
);

Map sessionOf(MockStore store, int id) =>
    (store.json('activities') as List)
            .expand((a) => a['sessions'] as List)
            .firstWhere((s) => s['id'] == id)
        as Map;

void main() {
  group('http', () {
    late http.Request sent;
    HttpBookingRepository repo(Object? body, [int status = 200]) =>
        HttpBookingRepository(
          ApiClient(
            baseUrl: Uri.parse('https://api.test'),
            client: MockClient((req) async {
              sent = req;
              return http.Response(
                body == null ? '' : jsonEncode(body),
                status,
              );
            }),
            readToken: () async => 't',
          ),
        );

    test('book and cancel use PUT and DELETE on the booking path', () async {
      await repo(null, 204).book(10);
      expect((sent.method, sent.url.path), ('PUT', '/api/sessions/10/booking'));
      await repo(null, 204).cancel(10);
      expect(
        (sent.method, sent.url.path),
        ('DELETE', '/api/sessions/10/booking'),
      );
    });

    test('mine reads my bookings', () async {
      expect(await repo(fixture('bookings')).mine(), hasLength(3));
      expect(sent.url.path, '/api/me/bookings');
    });

    test(
      'reflection reads saved answers and accepts an empty response',
      () async {
        expect(await repo(null).reflection(21), isNull);
        expect(
          (sent.method, sent.url.path),
          ('GET', '/api/sessions/21/reflection'),
        );
        final saved = await repo({
          'fit_clarity': 4,
          'note': 'seru',
          'next_step': 'another_session',
        }).reflection(21);
        expect(saved, (
          fitClarity: 4,
          note: 'seru',
          nextStep: NextStep.anotherSession,
        ));
      },
    );

    test('reflect puts the answers', () async {
      await repo(null, 204).reflect(
        21,
        fitClarity: 4,
        note: 'seru',
        nextStep: NextStep.anotherSession,
      );
      expect(
        (sent.method, sent.url.path),
        ('PUT', '/api/sessions/21/reflection'),
      );
      expect(jsonDecode(sent.body), {
        'fit_clarity': 4,
        'note': 'seru',
        'next_step': 'another_session',
      });
    });

    test('checkIn posts the code and returns the attendance time', () async {
      final at = await repo({'attended_at': '2026-12-01T09:05:00Z'})
          .checkIn(20, 'abc123');
      expect(sent.url.path, '/api/sessions/20/checkin');
      expect(jsonDecode(sent.body), {'code': 'abc123'});
      expect(at, DateTime.utc(2026, 12, 1, 9, 5));
    });
  });

  group('fake', () {
    late MockStore store;
    late FakeBookingRepository fake;
    setUp(() async {
      store = await testStore();
      fake = FakeBookingRepository(store, clock: () => MockStore.anchor);
    });

    test('booking takes a seat once even when repeated', () async {
      await fake.book(10);
      await fake.book(10);
      expect(sessionOf(store, 10)['remaining'], 1);
      expect(
        (await fake.mine()).where((b) => b.session.id == 10),
        hasLength(1),
      );
    });

    test('full and started sessions are refused', () async {
      expect(fake.book(11), apiError(409, 'sesi penuh'));
      expect(fake.book(20), apiError(409, 'booking ditutup'));
    });

    test('cancel gives the seat back', () async {
      await fake.book(10);
      await fake.cancel(10);
      expect(sessionOf(store, 10)['remaining'], 2);
      expect(
        (await fake.mine()).where(
          (b) => b.session.id == 10 && b.status.wire == 'booked',
        ),
        isEmpty,
      );
    });

    test(
      'check-in needs the right code, a booking, and an open window',
      () async {
        expect(
          fake.checkIn(20, '000000'),
          apiError(400, 'Kode tidak valid atau kedaluwarsa'),
        );
        expect(
          await fake.checkIn(20, FakeBookingRepository.demoCode),
          MockStore.anchor,
        );
        await fake.book(10);
        expect(
          fake.checkIn(10, FakeBookingRepository.demoCode),
          apiError(400, 'Check-in hanya saat sesi berlangsung'),
        );
        expect(
          fake.checkIn(99, FakeBookingRepository.demoCode),
          apiError(403, 'Kamu belum terdaftar di sesi ini'),
        );
      },
    );

    test('reflection needs attendance and a finished session', () async {
      expect(
        fake.reflect(20, fitClarity: 3, note: '', nextStep: NextStep.explore),
        apiError(403, 'Refleksi hanya setelah hadir dan sesi selesai'),
      );
      await fake.reflect(
        21,
        fitClarity: 5,
        note: 'mantap',
        nextStep: NextStep.join,
      );
      expect(
        (await fake.mine())
            .firstWhere((b) => b.session.id == 21)
            .reflectionDone,
        isTrue,
      );
    });
  });
}
