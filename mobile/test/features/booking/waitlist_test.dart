import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:unitry/core/api/api_client.dart';
import 'package:unitry/core/api/api_exception.dart';
import 'package:unitry/data/booking_repository.dart';
import 'package:unitry/data/mock/mock_store.dart';
import 'package:unitry/models/enums.dart';
import 'package:unitry/models/session.dart';

import '../../support/app_harness.dart';
import '../../support/fixtures.dart';
import '../../support/test_store.dart';

const fullSession = 11;

Future<void> openJoin(WidgetTester tester) async {
  final join = find.byKey(const Key('waitlist-join-$fullSession'));
  await tester.ensureVisible(join);
  await tester.pumpAndSettle();
  await tester.tap(join);
  await tester.pumpAndSettle();
}

void main() {
  group('repo contoh', () {
    late FakeBookingRepository repo;

    setUp(() async {
      repo = FakeBookingRepository(
        await testStore(),
        clock: () => MockStore.anchor,
      );
    });

    test(
      'mengantre memberi posisi setelah yang sudah mengantre, dan aman diulang',
      () async {
        expect(await repo.joinWaitlist(fullSession), 3);
        expect(await repo.joinWaitlist(fullSession), 3);
        final mine = await repo.myWaitlist();
        expect(mine, hasLength(1));
        expect(
          (mine.single.session.id, mine.single.position),
          (fullSession, 3),
        );
        expect(mine.single.session.waitlistCount, 3);
      },
    );

    test('keluar antrean membersihkan posisi dan aman diulang', () async {
      await repo.joinWaitlist(fullSession);
      await repo.leaveWaitlist(fullSession);
      await repo.leaveWaitlist(fullSession);
      expect(await repo.myWaitlist(), isEmpty);
      expect(await repo.joinWaitlist(fullSession), 3);
    });

    test('hanya sesi penuh yang bisa diantre', () async {
      // Sesi 10 masih punya kursi, sesi 30 tanpa batas, sesi 31 dibatalkan.
      for (final id in [10, 30, 31]) {
        await expectLater(
          repo.joinWaitlist(id),
          throwsA(isA<ApiException>().having((e) => e.status, 'status', 409)),
          reason: 'sesi $id',
        );
      }
      await expectLater(
        repo.joinWaitlist(9999),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 404)),
      );
    });

    test(
      'tidak bisa mengantre setelah sesi mulai atau bila sudah terdaftar',
      () async {
        final late = FakeBookingRepository(
          await testStore(),
          clock: () => DateTime.utc(2027),
        );
        await expectLater(
          late.joinWaitlist(fullSession),
          throwsA(isA<ApiException>()),
        );
        await repo.book(10);
        await expectLater(repo.joinWaitlist(10), throwsA(isA<ApiException>()));
      },
    );
  });

  group('repo http', () {
    test(
      'memanggil rute yang benar dan membaca posisi serta daftar antrean',
      () async {
        final calls = <String>[];
        final repo = HttpBookingRepository(
          ApiClient(
            baseUrl: Uri.parse('https://api.test'),
            client: MockClient((req) async {
              calls.add('${req.method} ${req.url.path}');
              if (req.url.path.endsWith('/me/waitlist')) {
                final first =
                    (fixture('activities') as List).first
                        as Map<String, dynamic>;
                final session = {
                  ...(first['sessions'] as List).first as Map<String, dynamic>,
                  'waitlist_position': 2,
                };
                final activity = {...first}..remove('sessions');
                return http.Response.bytes(
                  utf8.encode(
                    jsonEncode([
                      {'session': session, 'activity': activity, 'position': 2},
                    ]),
                  ),
                  200,
                );
              }
              if (req.method == 'PUT') {
                return http.Response(jsonEncode({'position': 4}), 200);
              }
              return http.Response('', 204);
            }),
            readToken: () async => 't',
          ),
        );
        expect(await repo.joinWaitlist(11), 4);
        await repo.leaveWaitlist(11);
        final mine = await repo.myWaitlist();
        expect(mine.single.position, 2);
        expect(mine.single.session.waitlistPosition, 2);
        expect(calls, [
          'PUT /api/sessions/11/waitlist',
          'DELETE /api/sessions/11/waitlist',
          'GET /api/me/waitlist',
        ]);
      },
    );
  });

  group('model', () {
    test('sesi lama tanpa kolom antrean tetap terbaca', () {
      final first =
          (fixture('activities') as List).first as Map<String, dynamic>;
      final json = Map<String, dynamic>.from(
        (first['sessions'] as List).first as Map,
      )..remove('waitlist_count');
      final s = Session.fromJson(json);
      expect(
        (s.waitlistCount, s.waitlistPosition, s.isWaiting),
        (0, null, false),
      );
    });

    test('jenis notifikasi baru "promoted" dikenali', () {
      expect(
        fromWire(NotificationKind.values, 'promoted'),
        NotificationKind.promoted,
      );
    });
  });

  group('layar', () {
    testWidgets('mengantre menampilkan posisi dan bisa keluar lagi', (
      tester,
    ) async {
      await pumpApp(tester, auth: await signedIn(), initial: '/activities/1');
      await openJoin(tester);
      expect(
        find.byKey(const Key('waitlist-leave-$fullSession')),
        findsOneWidget,
      );
      expect(find.textContaining('Kamu antre ke-3'), findsOneWidget);
      expect(find.byKey(const Key('waitlist-join-$fullSession')), findsNothing);

      await tester.tap(find.byKey(const Key('waitlist-leave-$fullSession')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('waitlist-join-$fullSession')),
        findsOneWidget,
      );
      expect(find.text('2 orang mengantre'), findsOneWidget);
    });

    testWidgets('jadwal menampilkan antrean di atas booking', (tester) async {
      final h = await pumpApp(
        tester,
        auth: await signedIn(),
        initial: '/activities/1',
      );
      await openJoin(tester);
      h.router.go('/schedule');
      await tester.pumpAndSettle();
      expect(find.textContaining('Daftar tunggu · antre ke-3'), findsOneWidget);
    });

    testWidgets('kegagalan dari server ditampilkan dan tombol tetap ada', (
      tester,
    ) async {
      await pumpApp(
        tester,
        auth: await signedIn(),
        initial: '/activities/1',
        override: (r, store) => r.copyWith(
          bookings: _Refusing(r.bookings as FakeBookingRepository),
        ),
      );
      await openJoin(tester);
      expect(find.text('Daftar tunggu sesi ini sudah penuh.'), findsOneWidget);
      expect(
        find.byKey(const Key('waitlist-join-$fullSession')),
        findsOneWidget,
      );
    });

    testWidgets('jadwal tanpa antrean tidak menampilkan bagian antrean', (
      tester,
    ) async {
      await pumpApp(tester, auth: await signedIn(), initial: '/schedule');
      expect(find.textContaining('Daftar tunggu'), findsNothing);
    });
  });
}

class _Refusing extends FakeBookingRepository {
  _Refusing(super.base) : super.from();

  @override
  Future<int> joinWaitlist(int sessionId) => throw const ApiException(
    'Daftar tunggu sesi ini sudah penuh.',
    status: 409,
  );
}
