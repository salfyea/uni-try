import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:unitry/core/api/api_client.dart';
import 'package:unitry/core/api/api_exception.dart';
import 'package:unitry/data/mock/mock_store.dart';
import 'package:unitry/data/open_house_repository.dart';
import 'package:unitry/features/checkin/checkin_code.dart';
import 'package:unitry/models/enums.dart';
import 'package:unitry/models/open_house.dart';

import '../../support/app_harness.dart';

const _json = {
  'id': 1,
  'title': 'Open House Unit',
  'starts_at': '2026-12-01T02:00:00Z',
  'ends_at': '2026-12-01T09:00:00Z',
  'location': 'Plaza',
  'campus': 'ganesha',
  'booths': 2,
  'visited': 1,
  'booth_list': [
    {
      'id': 5,
      'provider': {'id': 9, 'name': 'UKM Robotika', 'type': 'ukm'},
      'category': 'Teknologi',
      'visited': true,
      'interested': false,
    },
  ],
};

ApiClient _api(http.Client client) => ApiClient(
  baseUrl: Uri.parse('https://api.test'),
  client: client,
  readToken: () async => null,
);

http.Response _ok(Object body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status);

void main() {
  group('QR booth', () {
    test('format yang sah dan yang bukan', () {
      expect(parseBoothCode('unitry:booth:7:abc123'), (
        boothId: 7,
        code: 'abc123',
      ));
      expect(parseBoothCode('  unitry:booth:7:abc123\n'), isNotNull);
      for (final bad in [
        'unitry:checkin:7:abc123',
        'unitry:booth:x:abc',
        'unitry:booth:7:',
        'unitry:booth:7:a b',
        'https://unitry:booth:7:abc',
        '',
      ]) {
        expect(parseBoothCode(bad), isNull, reason: bad);
      }
      // QR check-in tidak dibaca sebagai booth, dan sebaliknya.
      expect(parseCheckinCode('unitry:booth:7:abc'), isNull);
    });
  });

  group('model dan repo http', () {
    test('model membaca acara dan booth', () {
      final house = OpenHouse.fromJson(_json);
      expect((house.booths, house.visited), (2, 1));
      expect(house.boothList.single.type, OrganizerType.ukm);
      expect(house.runningAt(DateTime.utc(2026, 12, 1, 3)), isTrue);
      expect(house.runningAt(DateTime.utc(2026, 12, 1, 9)), isFalse);
      expect(house.runningAt(DateTime.utc(2026, 12, 1, 1)), isFalse);
    });

    test('memanggil endpoint yang benar', () async {
      final calls = <String>[];
      final repo = HttpOpenHouseRepository(
        _api(
          MockClient((req) async {
            calls.add('${req.method} ${req.url.path}');
            return switch ((req.method, req.url.path)) {
              ('GET', '/api/open-houses') => _ok([_json]),
              ('GET', '/api/open-houses/1') => _ok(_json),
              ('POST', '/api/booths/5/visit') => _ok({
                'visited_at': '2026-12-01T03:00:00Z',
                'booth': {'id': 5, 'name': 'UKM Robotika', 'open_house': 'OHU'},
              }),
              ('PUT', '/api/booths/5/interest') ||
              ('DELETE', '/api/booths/5/interest') => http.Response('', 204),
              ('GET', '/api/me/booth-visits') => _ok([
                {
                  'booth_id': 5,
                  'open_house_id': 1,
                  'open_house': 'OHU',
                  'provider': {'id': 9, 'name': 'UKM Robotika'},
                  'category': 'Teknologi',
                  'visited_at': '2026-12-01T03:00:00Z',
                  'interested': true,
                },
              ]),
              _ => http.Response('', 404),
            };
          }),
        ),
      );
      expect((await repo.list()).single.title, 'Open House Unit');
      expect((await repo.detail(1)).boothList, hasLength(1));
      expect((await repo.visit(5, 'abc')).name, 'UKM Robotika');
      await repo.setInterest(5, true);
      await repo.setInterest(5, false);
      expect((await repo.myVisits()).single.interested, isTrue);
      expect(calls, [
        'GET /api/open-houses',
        'GET /api/open-houses/1',
        'POST /api/booths/5/visit',
        'PUT /api/booths/5/interest',
        'DELETE /api/booths/5/interest',
        'GET /api/me/booth-visits',
      ]);
    });
  });

  group('repo contoh', () {
    final now = MockStore.anchor;

    test(
      'kode salah ditolak, kode benar dua kali tetap satu stempel',
      () async {
        final repo = FakeOpenHouseRepository(clock: () => now);
        await expectLater(
          repo.visit(1, 'salah'),
          throwsA(isA<ApiException>().having((e) => e.status, 'status', 400)),
        );
        await repo.visit(1, FakeOpenHouseRepository.demoCode);
        await repo.visit(1, FakeOpenHouseRepository.demoCode);
        expect(await repo.myVisits(), hasLength(1));
        expect((await repo.list()).single.visited, 1);
        await expectLater(
          repo.visit(99, FakeOpenHouseRepository.demoCode),
          throwsA(isA<ApiException>().having((e) => e.status, 'status', 404)),
        );
      },
    );

    test('tertarik hanya setelah memindai', () async {
      final repo = FakeOpenHouseRepository(clock: () => now);
      await expectLater(
        repo.setInterest(1, true),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 409)),
      );
      await repo.visit(2, FakeOpenHouseRepository.demoCode);
      await repo.setInterest(2, true);
      expect(
        (await repo.detail(1)).boothList
            .firstWhere((b) => b.id == 2)
            .interested,
        isTrue,
      );
      await repo.setInterest(2, false);
      expect((await repo.myVisits()).single.interested, isFalse);
    });
  });

  group('layar', () {
    late ValueChanged<String> scan;

    testWidgets(
      'memindai QR booth memberi stempel dan muncul di halaman acara dan Passport',
      (tester) async {
        await pumpApp(
          tester,
          auth: await signedIn(),
          initial: '/scan',
          scanner: (onCode) {
            scan = onCode;
            return const SizedBox.shrink();
          },
        );
        scan('unitry:booth:1:${FakeOpenHouseRepository.demoCode}');
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Stempel booth UKM Robotika'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('scan-open-house')), findsOneWidget);
      },
    );

    testWidgets('kode booth yang salah dijelaskan', (tester) async {
      await pumpApp(
        tester,
        auth: await signedIn(),
        initial: '/scan',
        scanner: (onCode) {
          scan = onCode;
          return const SizedBox.shrink();
        },
      );
      scan('unitry:booth:1:salah');
      await tester.pumpAndSettle();
      expect(find.text('Kode QR tidak valid.'), findsOneWidget);
    });

    testWidgets('Beranda membuka halaman acara dan menampilkan booth', (
      tester,
    ) async {
      final h = await pumpApp(tester, auth: await signedIn());
      final tile = find.text('Open House Unit');
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(h.location, '/open-house');
      expect(find.text('0 dari 3 booth dikunjungi'), findsOneWidget);
      expect(find.text('UKM Robotika (contoh)'), findsOneWidget);
      expect(find.byKey(const Key('open-house-scan')), findsOneWidget);
      // Belum dikunjungi, jadi belum ada tombol tertarik.
      expect(find.byKey(const Key('booth-interest-1')), findsNothing);
    });

    Future<FakeOpenHouseRepository> visited() async {
      final repo = FakeOpenHouseRepository(clock: () => MockStore.anchor);
      await repo.visit(1, FakeOpenHouseRepository.demoCode);
      return repo;
    }

    testWidgets('tertarik adalah pilihan sadar dan bisa dibatalkan', (
      tester,
    ) async {
      final repo = await visited();
      await pumpApp(
        tester,
        auth: await signedIn(),
        initial: '/open-house',
        override: (r, store) => r.copyWith(openHouses: repo),
      );
      expect(find.text('Sudah dikunjungi'), findsOneWidget);
      expect(
        find.textContaining('baru terlihat oleh unit ini'),
        findsOneWidget,
      );
      final button = find.byKey(const Key('booth-interest-1'));
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.textContaining('Emailku sudah dibagikan'), findsOneWidget);
      await tester.tap(find.byKey(const Key('booth-interest-1')));
      await tester.pumpAndSettle();
      expect(find.text('Tertarik, boleh kabari aku'), findsOneWidget);
    });

    testWidgets('Passport menampilkan stempel booth hanya bila ada', (
      tester,
    ) async {
      final repo = await visited();
      await pumpApp(
        tester,
        auth: await signedIn(),
        initial: '/passport',
        override: (r, store) => r.copyWith(openHouses: repo),
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('booth-stamp-1')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('1 stempel booth'), findsOneWidget);
    });

    testWidgets(
      'Passport tanpa kunjungan booth tidak menampilkan bagian booth',
      (tester) async {
        await pumpApp(tester, auth: await signedIn(), initial: '/passport');
        expect(find.textContaining('stempel booth'), findsNothing);
      },
    );
  });
}
