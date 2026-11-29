import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/data/booking_repository.dart';
import 'package:unitry/features/booking/booking_controller.dart';
import 'package:unitry/models/booking.dart';
import 'package:unitry/models/waitlist_entry.dart';
import 'package:unitry/models/enums.dart';

class _SlowRepo implements BookingRepository {
  int books = 0;
  final gate = Completer<void>();

  @override
  Future<void> book(int sessionId) async {
    books++;
    await gate.future;
  }

  @override
  Future<void> cancel(int sessionId) async {}
  @override
  Future<List<Booking>> mine() async => [];
  @override
  Future<int> joinWaitlist(int sessionId) async => 1;
  @override
  Future<void> leaveWaitlist(int sessionId) async {}
  @override
  Future<List<WaitlistEntry>> myWaitlist() async => [];
  @override
  Future<Reflection?> reflection(int sessionId) async => null;
  @override
  Future<void> reflect(
    int sessionId, {
    int? fitClarity,
    required String note,
    required NextStep nextStep,
  }) async {}
  @override
  Future<DateTime> checkIn(int sessionId, String code) async =>
      DateTime.utc(2026);
}

void main() {
  test('a second tap while booking is ignored', () async {
    final repo = _SlowRepo();
    final c = BookingController(repo);

    final first = c.book(10);
    final second = c.book(10);
    expect(c.busy, isTrue);
    repo.gate.complete();

    expect(await first, BookOutcome.ok);
    expect(await second, BookOutcome.ignored);
    expect(repo.books, 1);
    expect(c.busy, isFalse);
  });
}
