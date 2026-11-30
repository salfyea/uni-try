import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/core/api/api_exception.dart';
import 'package:unitry/data/booking_repository.dart';

import '../../support/app_harness.dart';

class _AlwaysFull extends FakeBookingRepository {
  _AlwaysFull(super.inner) : super.from();
  @override
  Future<void> book(int sessionId) async =>
      throw const ApiException('sesi penuh', status: 409);
}

Finder sessionButton(String label) => find.widgetWithText(FilledButton, label);

void main() {
  testWidgets('booking a sprint session opens its ticket', (tester) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/activities/1',
    );
    await tester.tap(sessionButton('Daftar').first);
    await tester.pumpAndSettle();
    expect(h.location, '/tickets/10');
    expect(find.text('Gerakkan Robot Pertamamu'), findsOneWidget);
    expect(find.text('Batalkan'), findsOneWidget);
  });

  testWidgets('a full session cannot be booked but offers the waitlist', (
    tester,
  ) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/activities/1');
    final buttons = tester
        .widgetList<FilledButton>(sessionButton('Daftar'))
        .toList();
    // Hanya sesi yang masih punya kursi yang bisa didaftar; yang penuh menawarkan antrean.
    expect(buttons.map((b) => b.onPressed != null), [true]);
    expect(find.byKey(const Key('waitlist-join-11')), findsOneWidget);
    expect(find.text('2 orang mengantre'), findsOneWidget);
  });

  testWidgets('a conflict shows the server message and stays', (tester) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/activities/1',
      override: (r, store) => r.copyWith(
        bookings: _AlwaysFull(r.bookings as FakeBookingRepository),
      ),
    );
    await tester.tap(sessionButton('Daftar').first);
    await tester.pumpAndSettle();
    expect(find.text('sesi penuh'), findsOneWidget);
    expect(h.location, '/activities/1');
  });

  testWidgets('meetups offer "Aku ikut" except on cancelled sessions', (
    tester,
  ) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/activities/3');
    expect(sessionButton('Aku ikut'), findsOneWidget);
  });

  testWidgets('cancelling from the ticket returns to the schedule', (
    tester,
  ) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/activities/1',
    );
    await tester.tap(sessionButton('Daftar').first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Batalkan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, batalkan'));
    await tester.pumpAndSettle();

    expect(h.location, '/schedule');
    expect(find.text('Booking dibatalkan'), findsOneWidget);
  });

  testWidgets('schedule splits upcoming and history and shows cancellations', (
    tester,
  ) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/schedule');
    expect(find.text('Redesain Satu Layar Aplikasi Kampus'), findsOneWidget);
    expect(find.text('Dibatalkan (Hujan deras)'), findsOneWidget);

    await tester.tap(find.text('Riwayat'));
    await tester.pumpAndSettle();
    expect(find.text('Redesain Satu Layar Aplikasi Kampus'), findsOneWidget);
    expect(find.text('Lari Sore Saraga'), findsNothing);
  });

  testWidgets('empty schedule points to explore', (tester) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/schedule',
      seed: (s) => s.put('bookings', []),
    );
    expect(find.text('Belum ada jadwal. Yuk cari kegiatan!'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Jelajah'));
    await tester.pumpAndSettle();
    expect(h.location, '/explore');
  });

  testWidgets('an ongoing ticket offers check-in', (tester) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/tickets/20',
    );
    await tester.tap(find.text('Scan check-in'));
    await tester.pumpAndSettle();
    expect(h.location, '/scan');
  });

  testWidgets('an attended past ticket asks for a reflection', (tester) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/tickets/21',
    );
    expect(find.text('Scan check-in'), findsNothing);
    await tester.tap(find.text('Isi refleksi'));
    await tester.pumpAndSettle();
    expect(h.location, '/reflect/21');
  });

  testWidgets('unknown ticket says so', (tester) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/tickets/99');
    expect(find.text('Tiket tidak ditemukan'), findsOneWidget);
  });
}
