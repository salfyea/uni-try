import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:unitry/core/api/api_client.dart';
import 'package:unitry/core/api/api_exception.dart';
import 'package:unitry/data/buddy_repository.dart';
import 'package:unitry/models/buddy.dart';

import '../../support/app_harness.dart';

http.Response _ok(Object body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status);

void main() {
  group('model', () {
    test('membaca papan dengan kartu sendiri dan calon teman', () {
      final board = BuddyBoard.fromJson({
        'mine': {'id': 1, 'alias': 'Kucing', 'note': '', 'contact': '@k'},
        'others': [
          {
            'id': 2,
            'alias': 'Hantu',
            'note': 'halo',
            'state': 'received',
            'request_id': 9,
            'contact': '',
          },
          {
            'id': 3,
            'alias': 'Oren',
            'note': '',
            'state': 'matched',
            'request_id': null,
            'contact': '@oren',
          },
        ],
        'others_count': 2,
      });
      expect(board.mine!.alias, 'Kucing');
      expect(board.others.map((o) => o.state), [
        BuddyState.received,
        BuddyState.matched,
      ]);
      expect(
        (board.others.first.requestId, board.others.last.contact),
        (9, '@oren'),
      );
    });

    test('tanpa kartu sendiri, daftar kosong tetap terbaca', () {
      final board = BuddyBoard.fromJson({
        'mine': null,
        'others': [],
        'others_count': 4,
      });
      expect(board.mine, isNull);
      expect(board.others, isEmpty);
      expect(board.othersCount, 4);
    });
  });

  test('repo http memanggil endpoint yang benar', () async {
    final calls = <String>[];
    final bodies = <Object?>[];
    final repo = HttpBuddyRepository(
      ApiClient(
        baseUrl: Uri.parse('https://api.test'),
        client: MockClient((req) async {
          calls.add('${req.method} ${req.url.path}');
          bodies.add(req.body.isEmpty ? null : jsonDecode(req.body));
          if (req.method == 'GET') {
            return _ok({'mine': null, 'others': [], 'others_count': 0});
          }
          return req.url.path.endsWith('/request')
              ? _ok({'id': 5}, 201)
              : http.Response('', 204);
        }),
        readToken: () async => null,
      ),
    );
    await repo.board(3);
    await repo.save(3, alias: 'Kucing', note: 'halo', contact: '@k');
    await repo.invite(7);
    await repo.answer(8, accept: true);
    await repo.report(7);
    await repo.withdraw(3);
    expect(calls, [
      'GET /api/sessions/3/buddies',
      'PUT /api/sessions/3/buddy',
      'POST /api/buddy/posts/7/request',
      'PUT /api/buddy/requests/8',
      'POST /api/buddy/posts/7/report',
      'DELETE /api/sessions/3/buddy',
    ]);
    expect(bodies[1], {'alias': 'Kucing', 'note': 'halo', 'contact': '@k'});
    expect(bodies[3], {'accept': true});
  });

  group('repo contoh', () {
    test('kartu lain tersembunyi sampai kamu membuat kartu sendiri', () async {
      final repo = FakeBuddyRepository();
      final before = await repo.board(1);
      expect(before.others, isEmpty);
      expect(before.othersCount, 2);
      await repo.save(1, alias: 'Aku', note: '', contact: '');
      expect((await repo.board(1)).others, hasLength(2));
    });

    test(
      'alias dan catatan menolak tautan, email, dan nomor telepon',
      () async {
        final repo = FakeBuddyRepository();
        for (final bad in [
          'a@b.id',
          'https://x.id',
          '0812 3456 7890',
          'www.x',
        ]) {
          await expectLater(
            repo.save(1, alias: bad, note: '', contact: ''),
            throwsA(isA<ApiException>()),
            reason: bad,
          );
          await expectLater(
            repo.save(1, alias: 'Aku', note: bad, contact: ''),
            throwsA(isA<ApiException>()),
            reason: bad,
          );
        }
        // Kontak sengaja boleh memuat akun.
        await repo.save(1, alias: 'Aku', note: '', contact: '@aku');
      },
    );

    test(
      'terima membuka kontak, tolak menyembunyikan, tarik mengulang dari awal',
      () async {
        final repo = FakeBuddyRepository();
        await repo.save(1, alias: 'Aku', note: '', contact: '@aku');
        await repo.invite(101);
        await repo.answer(102, accept: true);
        var others = (await repo.board(1)).others;
        expect(others.firstWhere((o) => o.id == 101).state, BuddyState.sent);
        expect(others.firstWhere((o) => o.id == 102).state, BuddyState.matched);
        await repo.report(101);
        expect((await repo.board(1)).others.map((o) => o.id), [102]);
        await repo.withdraw(1);
        expect((await repo.board(1)).mine, isNull);
        await repo.save(1, alias: 'Aku', note: '', contact: '');
        others = (await repo.board(1)).others;
        expect(
          others.firstWhere((o) => o.id == 102).state,
          BuddyState.received,
        );
      },
    );

    test('mengajak tanpa kartu ditolak', () async {
      await expectLater(
        FakeBuddyRepository().invite(101),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 409)),
      );
    });
  });

  group('layar', () {
    testWidgets(
      'tiket sesi mendatang menawarkan cari teman dan membuka halamannya',
      (tester) async {
        final h = await pumpApp(
          tester,
          auth: await signedIn(),
          initial: '/tickets/20',
        );
        final button = find.byKey(const Key('open-buddy'));
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(h.location, '/buddy/20');
        expect(find.text('Teman kegiatan'), findsOneWidget);
      },
    );

    testWidgets('tiket sesi yang dibatalkan tidak menawarkan cari teman', (
      tester,
    ) async {
      await pumpApp(tester, auth: await signedIn(), initial: '/tickets/31');
      expect(find.byKey(const Key('open-buddy')), findsNothing);
    });

    testWidgets(
      'sebelum membuat kartu hanya jumlah yang terlihat, bukan orangnya',
      (tester) async {
        await pumpApp(tester, auth: await signedIn(), initial: '/buddy/1');
        expect(
          find.textContaining('2 orang lain sudah mencari teman'),
          findsOneWidget,
        );
        expect(find.text('Kucing Oren'), findsNothing);
        expect(find.byKey(const Key('buddy-alias')), findsOneWidget);
      },
    );

    testWidgets(
      'alias kosong tidak dikirim, dan nomor telepon ditolak dengan penjelasan',
      (tester) async {
        await pumpApp(tester, auth: await signedIn(), initial: '/buddy/1');
        await tester.tap(find.byKey(const Key('buddy-save')));
        await tester.pumpAndSettle();
        expect(find.text('Isi nama panggilan dulu.'), findsOneWidget);
        await tester.enterText(find.byKey(const Key('buddy-alias')), 'Aku');
        await tester.enterText(
          find.byKey(const Key('buddy-note')),
          'wa 081234567890',
        );
        await tester.tap(find.byKey(const Key('buddy-save')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Jangan menulis tautan'), findsWidgets);
        expect(find.text('Calon teman'), findsNothing);
      },
    );

    Future<void> optIn(WidgetTester tester) async {
      await tester.enterText(
        find.byKey(const Key('buddy-alias')),
        'Kucing Putih',
      );
      await tester.enterText(find.byKey(const Key('buddy-contact')), '@putih');
      await tester.tap(find.byKey(const Key('buddy-save')));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'membuat kartu menampilkan calon teman; mengajak lalu menunggu',
      (tester) async {
        await pumpApp(tester, auth: await signedIn(), initial: '/buddy/1');
        await optIn(tester);
        expect(find.text('Kartumu'), findsOneWidget);
        expect(find.text('Kucing Oren'), findsOneWidget);
        await tester.ensureVisible(find.byKey(const Key('buddy-invite-101')));
        await tester.tap(find.byKey(const Key('buddy-invite-101')));
        await tester.pumpAndSettle();
        expect(find.text('Menunggu jawaban'), findsOneWidget);
      },
    );

    testWidgets(
      'menerima ajakan membuka kontak; menolak menghilangkan kartunya',
      (tester) async {
        await pumpApp(tester, auth: await signedIn(), initial: '/buddy/1');
        await optIn(tester);
        expect(find.text('Mengajakmu'), findsOneWidget);
        final accept = find.byKey(const Key('buddy-accept-102'));
        await tester.ensureVisible(accept);
        await tester.tap(accept);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('buddy-contact-102')), findsOneWidget);
        expect(find.textContaining('tidak menitipkan kontak'), findsOneWidget);
      },
    );

    testWidgets('menolak ajakan menghilangkan kartu itu', (tester) async {
      await pumpApp(tester, auth: await signedIn(), initial: '/buddy/1');
      await optIn(tester);
      final decline = find.byKey(const Key('buddy-decline-102'));
      await tester.ensureVisible(decline);
      await tester.tap(decline);
      await tester.pumpAndSettle();
      expect(find.text('Burung Hantu'), findsNothing);
    });

    testWidgets('melaporkan meminta konfirmasi dan menyembunyikan kartu', (
      tester,
    ) async {
      await pumpApp(tester, auth: await signedIn(), initial: '/buddy/1');
      await optIn(tester);
      final report = find.byKey(const Key('buddy-report-101'));
      await tester.ensureVisible(report);
      await tester.tap(report);
      await tester.pumpAndSettle();
      expect(find.text('Laporkan kartu ini?'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(find.text('Kucing Oren'), findsOneWidget);
      await tester.tap(report);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Laporkan'));
      await tester.pumpAndSettle();
      expect(find.text('Kucing Oren'), findsNothing);
    });

    testWidgets('menarik kartu meminta konfirmasi dan mengembalikan formulir', (
      tester,
    ) async {
      await pumpApp(tester, auth: await signedIn(), initial: '/buddy/1');
      await optIn(tester);
      await tester.tap(find.byKey(const Key('buddy-withdraw')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Tarik'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('buddy-alias')), findsOneWidget);
      expect(find.text('Kucing Oren'), findsNothing);
    });
  });
}
