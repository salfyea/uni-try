// Tes untuk temuan review akhir baseline (I1 sampai I5, M3, M6, M8).
import 'dart:async';
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:unitry/core/api/api_client.dart';
import 'package:unitry/core/api/api_exception.dart';
import 'package:unitry/core/auth/token_store.dart';
import 'package:unitry/core/state/async_state.dart';
import 'package:unitry/core/state/loader.dart';
import 'package:unitry/data/auth_repository.dart';
import 'package:unitry/data/booking_repository.dart';
import 'package:unitry/data/catalog_repository.dart';
import 'package:unitry/data/mock/mock_store.dart';
import 'package:unitry/data/passport_repository.dart';
import 'package:unitry/data/profile_repository.dart';
import 'package:unitry/features/auth/auth_controller.dart';
import 'package:unitry/features/checkin/checkin_code.dart';
import 'package:unitry/features/explore/explore_controller.dart';
import 'package:unitry/features/notifications/notification_controller.dart';
import 'package:unitry/models/activity.dart';
import 'package:unitry/models/app_notification.dart';
import 'package:unitry/models/enums.dart';
import 'package:unitry/models/profile.dart';

import 'support/app_harness.dart';
import 'support/test_store.dart';

ApiClient client(MockClientHandler h) => ApiClient(
  baseUrl: Uri.parse('https://api.test'),
  client: MockClient(h),
  readToken: () async => null,
);

class _BrokenCatalog extends FakeCatalogRepository {
  _BrokenCatalog(super.store);
  @override
  Future<Activity> activity(int id) async =>
      throw const FormatException('kind baru');
  @override
  Future<List<Activity>> activities({
    ActivityKind? kind,
    String? q,
    String? tag,
    ActivityLevel? level,
    Campus? campus,
  }) async => throw const FormatException('kind baru');
}

class _BrokenNotifications extends FakePassportRepository {
  _BrokenNotifications(super.store);
  @override
  Future<List<AppNotification>> notifications() async =>
      throw const FormatException('kind confirm');
}

class _FlakyProfile extends FakeProfileRepository {
  _FlakyProfile(super.store);
  int calls = 0;
  @override
  Future<Profile?> fetch() {
    if (calls++ == 0) {
      throw const ApiException('Server sedang bangun, coba lagi.');
    }
    return super.fetch();
  }
}

class _HangingLogout extends FakeAuthRepository {
  @override
  Future<void> logout() => Completer<void>().future;
}

void main() {
  group('I1: unexpected errors become a retryable failure', () {
    test('2xx with an HTML body', () async {
      final api = client(
        (_) async => http.Response('<html>login wifi</html>', 200),
      );
      await expectLater(
        api.get('/x'),
        throwsA(
          isA<ApiException>().having((e) => e.message, 'message', genericError),
        ),
      );
    });

    test('TLS handshake failure', () async {
      final api = client(
        (_) async => throw const HandshakeException('bad cert'),
      );
      await expectLater(
        api.get('/x'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'm',
            'Tidak ada koneksi internet.',
          ),
        ),
      );
    });

    test('Loader turns any error into AsyncFailure', () async {
      final loader = Loader<int>(() async => throw const FormatException('x'));
      await loader.load();
      expect((loader.state as AsyncFailure).message, genericError);
    });

    test('ExploreController turns any error into AsyncFailure', () async {
      final c = ExploreController(
        _BrokenCatalog(await testStore()),
        campus: Campus.ganesha,
      );
      await pumpEventQueue();
      expect((c.state as AsyncFailure).message, genericError);
    });

    test('NotificationController survives a bad payload', () async {
      final c = NotificationController(_BrokenNotifications(await testStore()));
      await c.load();
      expect(c.unreadCount, 0);
    });

    testWidgets('activity page offers retry on a bad payload', (tester) async {
      await pumpApp(
        tester,
        auth: await signedIn(),
        initial: '/activities/1',
        override: (r, store) => r.copyWith(catalog: _BrokenCatalog(store)),
      );
      expect(find.text(genericError), findsOneWidget);
      expect(find.text('Coba lagi'), findsOneWidget);
    });
  });

  group('I2: unverified accounts can reach verification', () {
    testWidgets('login 403 goes to /verify with the email kept', (
      tester,
    ) async {
      final auth = fakeAuth();
      final h = await pumpApp(tester, auth: auth, initial: '/login');
      await tester.enterText(
        find.byKey(const Key('email')),
        'belum@mahasiswa.itb.ac.id',
      );
      await tester.enterText(find.byKey(const Key('password')), 'rahasia123');
      await tester.tap(find.byKey(const Key('submit')));
      await tester.pumpAndSettle();
      expect(h.location, '/verify');
      expect(auth.pendingEmail, 'belum@mahasiswa.itb.ac.id');
    });

    testWidgets('verify page lets the user change the email', (tester) async {
      final h = await pumpApp(tester, initial: '/verify');
      await tester.tap(find.text('Ganti email'));
      await tester.pumpAndSettle();
      expect(h.location, '/register');
    });
  });

  group('I3 + I4: scanning without a ticket and returning', () {
    testWidgets('home offers a scanner and walk-in meetups can check in', (
      tester,
    ) async {
      late ValueChanged<String> scan;
      final h = await pumpApp(
        tester,
        auth: await signedIn(),
        seed: (s) {
          final meetup = (s.json('activities') as List)[2] as Map;
          ((meetup['sessions'] as List)[1] as Map)
            ..['status'] = 'published'
            ..['starts_at'] = '2026-12-01T08:45:00.000Z'
            ..['cancel_reason'] = null;
          s.put('bookings', [
            for (final b in s.json('bookings') as List)
              if (b['session']['id'] != 31) b,
          ]);
        },
        scanner: (onCode) {
          scan = onCode;
          return const SizedBox.shrink();
        },
      );
      await tester.tap(find.byTooltip('Scan check-in'));
      await tester.pumpAndSettle();
      expect(h.location, '/scan');

      scan('unitry:checkin:31:${FakeBookingRepository.demoCode}');
      await tester.pumpAndSettle();
      expect(find.text('Check-in berhasil'), findsOneWidget);

      await tester.tap(find.text('Selesai'));
      await tester.pumpAndSettle();
      expect(h.location, '/home');
    });

    testWidgets('scanning from a ticket returns to the refreshed ticket', (
      tester,
    ) async {
      late ValueChanged<String> scan;
      final h = await pumpApp(
        tester,
        auth: await signedIn(),
        initial: '/tickets/20',
        scanner: (onCode) {
          scan = onCode;
          return const SizedBox.shrink();
        },
      );
      await tester.tap(find.text('Scan check-in'));
      await tester.pumpAndSettle();
      scan('unitry:checkin:20:${FakeBookingRepository.demoCode}');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Selesai'));
      await tester.pumpAndSettle();

      expect(h.location, '/tickets/20');
      expect(find.textContaining('Hadir'), findsOneWidget);
      expect(find.text('Scan check-in'), findsNothing);
    });

    testWidgets('an unexpected scan error does not freeze the scanner', (
      tester,
    ) async {
      late ValueChanged<String> scan;
      var calls = 0;
      await pumpApp(
        tester,
        auth: await signedIn(),
        initial: '/scan',
        override: (r, store) => r.copyWith(
          bookings: _ThrowOnce(
            r.bookings as FakeBookingRepository,
            () => calls++,
          ),
        ),
        scanner: (onCode) {
          scan = onCode;
          return const SizedBox.shrink();
        },
      );
      scan('unitry:checkin:20:111111');
      await tester.pumpAndSettle();
      expect(find.text(genericError), findsOneWidget);
      scan('unitry:checkin:20:${FakeBookingRepository.demoCode}');
      await tester.pumpAndSettle();
      expect(find.text('Check-in berhasil'), findsOneWidget);
      expect(calls, 2);
    });

    test('fake refuses check-in on a cancelled session', () async {
      final repo = FakeBookingRepository(
        await testStore(),
        clock: () => MockStore.anchor,
      );
      await expectLater(
        repo.checkIn(31, FakeBookingRepository.demoCode),
        throwsA(
          isA<ApiException>().having((e) => e.message, 'm', 'sesi dibatalkan'),
        ),
      );
    });
  });

  group('I5: a failed profile load is visible and retried', () {
    testWidgets('profile page shows the error with retry', (tester) async {
      await pumpApp(
        tester,
        auth: await signedIn(),
        initial: '/profile',
        override: (r, store) => r.copyWith(profile: _FlakyProfile(store)),
      );
      expect(find.text('Server sedang bangun, coba lagi.'), findsOneWidget);
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();
      expect(find.text('Desain'), findsOneWidget);
    });

    testWidgets('opening home retries a failed profile load', (tester) async {
      late _FlakyProfile flaky;
      await pumpApp(
        tester,
        auth: await signedIn(),
        override: (r, store) =>
            r.copyWith(profile: flaky = _FlakyProfile(store)),
      );
      expect(flaky.calls, 2);
    });
  });

  testWidgets('M3: closed recruitment hides the form after a join reflection', (
    tester,
  ) async {
    await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/reflect/21',
      seed: (s) => ((s.json('providers') as List)[1] as Map)
        ..['join_url'] = 'https://example.com/oprec-desain'
        ..['oprec_until'] = '2026-11-01T00:00:00Z',
    );
    await tester.tap(find.text('5'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ingin bergabung'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kirim'));
    await tester.pumpAndSettle();
    expect(find.text('Refleksi tersimpan'), findsOneWidget);
    expect(find.text('Buka formulir resmi'), findsNothing);
  });

  test('M6: sign-out does not wait for a stuck server', () {
    fakeAsync((async) {
      final tokens = MemoryTokenStore();
      final auth = AuthController(_HangingLogout(), tokens);
      auth.login('a@mahasiswa.itb.ac.id', 'rahasia123');
      async.flushMicrotasks();

      var done = false;
      auth.logout().then((_) => done = true);
      async.elapse(const Duration(seconds: 6));

      expect(done, isTrue);
      expect(auth.isLoggedIn, isFalse);
    });
  });

  test('M8: an absurdly long session id is rejected, not a crash', () {
    expect(
      parseCheckinCode('unitry:checkin:99999999999999999999999999:424242'),
      isNull,
    );
  });
}

class _ThrowOnce extends FakeBookingRepository {
  _ThrowOnce(super.inner, this.onCall) : super.from();
  final void Function() onCall;
  var _thrown = false;

  @override
  Future<DateTime> checkIn(int sessionId, String code) {
    onCall();
    if (!_thrown) {
      _thrown = true;
      throw StateError('bug tak terduga');
    }
    return super.checkIn(sessionId, code);
  }
}
