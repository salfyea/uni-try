import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/data/booking_repository.dart';

import '../../support/app_harness.dart';

class _CountingCheckIn extends FakeBookingRepository {
  _CountingCheckIn(super.inner) : super.from();
  int calls = 0;

  @override
  Future<DateTime> checkIn(int sessionId, String code) {
    calls++;
    return super.checkIn(sessionId, code);
  }
}

void main() {
  late ValueChanged<String> scan;
  late _CountingCheckIn repo;

  Future<void> openScanner(WidgetTester tester) async {
    await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/scan',
      override: (r, store) => r.copyWith(
        bookings: repo = _CountingCheckIn(r.bookings as FakeBookingRepository),
      ),
      scanner: (onCode) {
        scan = onCode;
        return const SizedBox.shrink();
      },
    );
  }

  Future<void> feed(WidgetTester tester, String raw) async {
    scan(raw);
    await tester.pumpAndSettle();
  }

  testWidgets('a foreign QR is explained', (tester) async {
    await openScanner(tester);
    await feed(tester, 'https://example.com');
    expect(find.text('QR ini bukan QR check-in UniTRY.'), findsOneWidget);
    expect(repo.calls, 0);
  });

  testWidgets('a valid code checks in once even if the camera repeats it', (
    tester,
  ) async {
    await openScanner(tester);
    await feed(tester, 'unitry:checkin:20:${FakeBookingRepository.demoCode}');
    await feed(tester, 'unitry:checkin:20:${FakeBookingRepository.demoCode}');
    expect(find.text('Check-in berhasil'), findsOneWidget);
    expect(repo.calls, 1);
  });

  testWidgets('a wrong code shows the server message', (tester) async {
    await openScanner(tester);
    await feed(tester, 'unitry:checkin:20:000000');
    expect(find.text('Kode tidak valid atau kedaluwarsa'), findsOneWidget);
  });
}
