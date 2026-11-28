import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:unitry/core/api/api_client.dart';
import 'package:unitry/data/booking_repository.dart';
import 'package:unitry/data/mock/mock_store.dart';
import 'package:unitry/data/passport_repository.dart';
import 'package:unitry/features/notifications/notification_controller.dart';

import '../../support/app_harness.dart';
import '../../support/fixtures.dart';
import '../../support/test_store.dart';

void main() {
  test('http repo reads passport and notifications', () async {
    final paths = <String>[];
    final repo = HttpPassportRepository(
      ApiClient(
        baseUrl: Uri.parse('https://api.test'),
        client: MockClient((req) async {
          paths.add(req.url.path);
          final name = req.url.path.endsWith('passport')
              ? 'passport'
              : 'notifications';
          return http.Response(jsonEncode(fixture(name)), 200);
        }),
        readToken: () async => 't',
      ),
    );
    expect(await repo.stamps(), hasLength(1));
    expect(await repo.notifications(), hasLength(1));
    expect(paths, ['/api/me/passport', '/api/me/notifications']);
  });

  test('fake passport is built from verified attendance', () async {
    final store = await testStore();
    final repo = FakePassportRepository(store);
    expect((await repo.stamps()).single.category, 'Desain');

    await FakeBookingRepository(
      store,
      clock: () => MockStore.anchor,
    ).checkIn(20, FakeBookingRepository.demoCode);
    expect(await repo.stamps(), hasLength(2));
  });

  test('unread count ignores read notifications', () async {
    final store = await testStore();
    final c = NotificationController(FakePassportRepository(store));
    await c.load();
    expect(c.unreadCount, 1);
    ((store.json('notifications') as List).first as Map)['read'] = true;
    await c.load();
    expect(c.unreadCount, 0);
  });

  testWidgets('passport shows every stamp as a tile with details', (tester) async {
    await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/passport',
      seed: (s) => (s.json('bookings') as List)[0]['attended_at'] =
          '2026-12-01T08:50:00Z',
    );
    expect(find.text('2 stempel'), findsOneWidget);
    expect(
      find.text('Redesain Satu Layar Aplikasi Kampus'),
      findsNWidgets(2),
    );
    // Stempel dibuka lewat ketukan dan menampilkan penyelenggara serta kategorinya.
    await tester.tap(find.text('Redesain Satu Layar Aplikasi Kampus').first);
    await tester.pumpAndSettle();
    expect(find.text('UKM Desain (contoh) · Desain'), findsOneWidget);
  });

  testWidgets('empty passport invites a first try', (tester) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/passport',
      seed: (s) => s.put('bookings', []),
    );
    expect(
      find.text('Belum ada stempel. Yuk coba satu kegiatan!'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Jelajah'));
    await tester.pumpAndSettle();
    expect(h.location, '/explore');
  });
}
