import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:unitry/core/api/api_client.dart';
import 'package:unitry/data/catalog_repository.dart';
import 'package:unitry/data/mock/mock_store.dart';
import 'package:unitry/features/oprec/oprec_logic.dart';
import 'package:unitry/models/enums.dart';
import 'package:unitry/models/oprec.dart';

import '../../support/app_harness.dart';
import '../../support/test_store.dart';

// Senin 30 November 2026, 16.00 WIB.
final now = DateTime.utc(2026, 11, 30, 9);

void main() {
  group('membaca jendela bulan', () {
    test('berbagai tulisan', () {
      expect(parseMonthWindow('Okt–Feb'), (start: 10, end: 2));
      expect(parseMonthWindow('Apr-Agu'), (start: 4, end: 8));
      expect(parseMonthWindow('Mei–Agu'), (start: 5, end: 8));
      expect(parseMonthWindow('Januari sampai Maret'), (start: 1, end: 3));
      expect(parseMonthWindow('okt — des'), (start: 10, end: 12));
      expect(parseMonthWindow('Agustus'), (start: 8, end: 8));
      expect(parseMonthWindow('Sept–Nov'), (start: 9, end: 11));
      expect(parseMonthWindow('Agt-Okt'), (start: 8, end: 10));
    });

    test('semua jendela yang ada di katalog ITB terbaca', () {
      for (final text in [
        'Agu–Okt',
        'Apr–Agu',
        'Feb–Apr',
        'Jan–Mar',
        'Mei–Agu',
        'Mei–Jul',
        'Okt–Feb',
      ]) {
        expect(parseMonthWindow(text), isNotNull, reason: text);
      }
    });

    test('bentuk yang tidak dikenal menghasilkan null, bukan tebakan', () {
      for (final bad in [
        '',
        '   ',
        '–',
        'Okt–',
        'sepanjang tahun',
        '12-3',
        'Q4',
        'Okt–Feb–Mar',
        'ab',
        'xyz–abc',
      ]) {
        expect(parseMonthWindow(bad), isNull, reason: bad);
      }
    });

    test('jendela melewati tahun dihitung benar untuk setiap bulan', () {
      const w = (start: 10, end: 2);
      final inside = [
        for (var m = 1; m <= 12; m++)
          if (windowContains(w, m)) m,
      ];
      expect(inside, [1, 2, 10, 11, 12]);
      const normal = (start: 4, end: 8);
      expect(
        [
          for (var m = 1; m <= 12; m++)
            if (windowContains(normal, m)) m,
        ],
        [4, 5, 6, 7, 8],
      );
      const single = (start: 8, end: 8);
      expect(
        [
          for (var m = 1; m <= 12; m++)
            if (windowContains(single, m)) m,
        ],
        [8],
      );
    });
  });

  group('fase dan tanggal berikutnya', () {
    test('sedang buka, segera, atau nanti menurut bulan WIB', () {
      const w = (start: 10, end: 2);
      expect(windowPhase(w, now), WindowPhase.open); // November
      expect(
        windowPhase(w, DateTime.utc(2026, 9, 10)),
        WindowPhase.soon,
      ); // September, buka Oktober
      expect(windowPhase(w, DateTime.utc(2026, 6, 10)), WindowPhase.later);
      expect(
        windowPhase((start: 1, end: 1), DateTime.utc(2026, 12, 15)),
        WindowPhase.soon,
      ); // lewat tahun
    });

    test('bulan ditentukan di WIB, bukan UTC', () {
      // 31 Okt 20.00 UTC sudah 1 Nov 03.00 WIB.
      const w = (start: 11, end: 12);
      expect(windowPhase(w, DateTime.utc(2026, 10, 31, 20)), WindowPhase.open);
      expect(windowPhase(w, DateTime.utc(2026, 10, 31, 10)), WindowPhase.soon);
    });

    test('pembukaan berikutnya jatuh di tanggal 1 bulan awal, dan null bila sedang buka', () {
      expect(nextOpening((start: 10, end: 2), now), isNull);
      expect(nextOpening((start: 4, end: 8), now), DateTime.utc(2027, 4, 1));
      expect(nextOpening((start: 12, end: 12), now), DateTime.utc(2026, 12, 1));
      expect(
        nextOpening((start: 12, end: 12), DateTime.utc(2026, 11, 30, 17)),
        isNull,
      ); // sudah 1 Des WIB
      expect(nextOpening((start: 1, end: 3), now), DateTime.utc(2027, 1, 1));
    });

    test(
      'pengingat penutupan: pertengahan bulan penutup, paling cepat besok',
      () {
        expect(
          closingReminder((start: 10, end: 2), now),
          DateTime.utc(2027, 2, 15),
        ); // November, penutup Februari tahun depan
        expect(
          closingReminder((start: 10, end: 2), DateTime.utc(2027, 1, 20)),
          DateTime.utc(2027, 2, 15),
        );
        expect(
          closingReminder((start: 4, end: 8), DateTime.utc(2026, 8, 20)),
          DateTime.utc(2026, 8, 21),
        ); // lewat tanggal 15
        expect(
          closingReminder((start: 11, end: 12), now),
          DateTime.utc(2026, 12, 15),
        );
      },
    );

    test('label jendela', () {
      expect(windowLabel((start: 10, end: 2)), 'Oktober sampai Februari');
      expect(windowLabel((start: 8, end: 8)), 'Agustus');
    });
  });

  group('tenggat', () {
    test('label menurut selisih hari di WIB', () {
      final end = DateTime.utc(2026, 12, 20, 16, 59, 59); // 20 Des 23.59 WIB
      expect(deadlineLabel(end, now), 'Tutup 20 Des · 20 hari lagi');
      expect(
        deadlineLabel(DateTime.utc(2026, 11, 30, 16, 59, 59), now),
        'Tutup hari ini',
      );
      expect(
        deadlineLabel(DateTime.utc(2026, 12, 1, 16, 59, 59), now),
        'Tutup besok',
      );
      expect(
        deadlineLabel(DateTime.utc(2026, 11, 29, 16, 59, 59), now),
        'Sudah ditutup',
      );
    });

    test('pengingat dua hari sebelum tutup, tetapi tidak sebelum besok', () {
      expect(
        deadlineReminder(DateTime.utc(2026, 12, 20, 16, 59, 59), now),
        DateTime.utc(2026, 12, 18),
      );
      expect(
        deadlineReminder(DateTime.utc(2026, 12, 1, 16, 59, 59), now),
        DateTime.utc(2026, 12, 1),
      );
      expect(
        deadlineReminder(DateTime.utc(2026, 11, 30, 16, 59, 59), now),
        DateTime.utc(2026, 12, 1),
      );
    });
  });

  group('tautan kalender', () {
    test('acara sehari penuh, selalu https, dan teks di-encode', () {
      final uri = googleCalendarUrl(
        title: 'Oprec A&B = "ITB"',
        day: DateTime.utc(2026, 12, 31),
        details: 'Baris 1\nBaris 2 #x',
      );
      expect(uri.scheme, 'https');
      expect(uri.host, 'calendar.google.com');
      expect(uri.queryParameters['action'], 'TEMPLATE');
      expect(uri.queryParameters['dates'], '20261231/20270101');
      expect(uri.queryParameters['text'], 'Oprec A&B = "ITB"');
      expect(uri.queryParameters['details'], 'Baris 1\nBaris 2 #x');
      expect(uri.toString(), isNot(contains(' ')));
    });

    test('teks terlalu panjang dipotong', () {
      final uri = googleCalendarUrl(
        title: 'x' * 500,
        day: DateTime.utc(2026, 1, 1),
        details: 'y' * 5000,
      );
      expect(uri.queryParameters['text']!.length, 200);
      expect(uri.queryParameters['details']!.length, 800);
    });
  });

  group('model dan repo', () {
    test('model membaca respons dan hanya menerima tautan https', () {
      OprecItem item(String? url) => OprecItem.fromJson({
        'provider': {'id': 1, 'name': 'UKM', 'type': 'ukm'},
        'category': 'Teknologi',
        'join_url': url,
        'oprec_until': '2026-12-20T16:59:59Z',
      });
      expect(
        item('https://daftar.example/x').safeJoinUri.toString(),
        'https://daftar.example/x',
      );
      for (final bad in [
        null,
        '',
        'http://x.example',
        'javascript:alert(1)',
        'https://',
        'bukan tautan',
      ]) {
        expect(item(bad).safeJoinUri, isNull, reason: '$bad');
      }
      expect(item(null).type, OrganizerType.ukm);
    });

    test('repo http membaca daftar', () async {
      final repo = HttpCatalogRepository(
        ApiClient(
          baseUrl: Uri.parse('https://api.test'),
          client: MockClient((req) async {
            expect(req.url.path, '/api/oprec');
            return http.Response.bytes(
              utf8.encode(
                jsonEncode([
                  {
                    'provider': {
                      'id': 7,
                      'name': 'Aksantara (contoh)',
                      'type': 'ukm',
                    },
                    'category': 'Teknologi',
                    'join_url': null,
                    'oprec_until': '2026-12-20T16:59:59Z',
                  },
                ]),
              ),
              200,
            );
          }),
          readToken: () async => null,
        ),
      );
      final items = await repo.openRecruitments();
      expect(
        (items.single.providerId, items.single.name),
        (7, 'Aksantara (contoh)'),
      );
    });

    test('repo contoh hanya memuat yang belum lewat tenggat', () async {
      final store = await testStore();
      expect(
        (await FakeCatalogRepository(
          store,
          clock: () => MockStore.anchor,
        ).openRecruitments()).map((i) => i.providerId),
        [1],
      );
      expect(
        await FakeCatalogRepository(
          store,
          clock: () => DateTime.utc(2027),
        ).openRecruitments(),
        isEmpty,
      );
    });
  });

  group('layar', () {
    testWidgets('Beranda membuka kalender oprec', (tester) async {
      final h = await pumpApp(tester, auth: await signedIn());
      await tester.ensureVisible(find.text('Kalender oprec'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kalender oprec'));
      await tester.pumpAndSettle();
      expect(h.location, '/oprec');
    });

    testWidgets(
      'menampilkan yang dibuka, kepanitiaan menurut bulan, dan membuka tautan',
      (tester) async {
        final opened = <Uri>[];
        await pumpApp(
          tester,
          auth: await signedIn(),
          initial: '/oprec',
          openLink: (uri) async {
            opened.add(uri);
            return true;
          },
        );
        expect(find.text('UKM Robotika (contoh)'), findsOneWidget);
        expect(find.textContaining('hari lagi'), findsWidgets);
        expect(find.textContaining('perkiraan dari pola'), findsOneWidget);
        // Anchor di mock adalah 1 Desember 2026, jadi OSKM (Apr–Agu) masih "nanti" dan AMI (Okt–Feb) sedang buka.
        expect(find.text('Aku Masuk ITB (AMI)'), findsOneWidget);
        expect(
          find.text('Kepanitiaan yang biasanya buka sekarang'),
          findsOneWidget,
        );

        final join = find.byKey(const Key('oprec-join-1'));
        await tester.ensureVisible(join);
        await tester.pumpAndSettle();
        await tester.tap(join);
        await tester.pump();
        expect(opened.single.toString(), 'https://example.com/oprec-robotika');

        final remind = find.byKey(const Key('oprec-remind-1'));
        await tester.ensureVisible(remind);
        await tester.pumpAndSettle();
        await tester.tap(remind);
        await tester.pump();
        expect(opened.last.host, 'calendar.google.com');
        expect(opened.last.queryParameters['text'], contains('UKM Robotika'));
      },
    );

    testWidgets('tanpa oprec dibuka pesan ramah tetap muncul', (tester) async {
      await pumpApp(
        tester,
        auth: await signedIn(),
        initial: '/oprec',
        seed: (s) => s.put('providers', [
          {
            'id': 2,
            'type': 'ukm',
            'name': 'UKM Desain (contoh)',
            'description': 'x',
            'category': 'Desain',
            'cover_url': null,
            'join_url': null,
            'oprec_until': null,
          },
        ]),
      );
      expect(
        find.textContaining('Belum ada penyelenggara yang membuka oprec'),
        findsOneWidget,
      );
    });

    testWidgets('tautan yang gagal dibuka memberi tahu pengguna', (
      tester,
    ) async {
      await pumpApp(
        tester,
        auth: await signedIn(),
        initial: '/oprec',
        openLink: (_) async => false,
      );
      final join = find.byKey(const Key('oprec-join-1'));
      await tester.ensureVisible(join);
      await tester.pumpAndSettle();
      await tester.tap(join);
      await tester.pumpAndSettle();
      expect(find.text('Tautan tidak bisa dibuka.'), findsOneWidget);
    });
  });
}
