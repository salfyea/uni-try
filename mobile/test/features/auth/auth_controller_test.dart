import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/core/auth/token_store.dart';
import 'package:unitry/data/auth_repository.dart';
import 'package:unitry/features/auth/auth_controller.dart';

void main() {
  late MemoryTokenStore tokens;
  late AuthController auth;

  setUp(() {
    tokens = MemoryTokenStore();
    auth = AuthController(FakeAuthRepository(), tokens);
  });

  test('login stores the token', () async {
    await auth.login('a@mahasiswa.itb.ac.id', 'rahasia123');
    expect(auth.isLoggedIn, isTrue);
    expect(await tokens.read(), isNotNull);
    expect(auth.busy, isFalse);
  });

  test('failed login keeps the server message and clears busy', () async {
    await auth.login('a@mahasiswa.itb.ac.id', 'pendek');
    expect(auth.isLoggedIn, isFalse);
    expect(auth.error, 'email atau kata sandi salah');
    expect(auth.busy, isFalse);
  });

  test('register then verify logs in with the pending email', () async {
    await auth.register('a@mahasiswa.itb.ac.id', 'rahasia123');
    expect(auth.pendingEmail, 'a@mahasiswa.itb.ac.id');
    await auth.verify(FakeAuthRepository.demoCode);
    expect(auth.isLoggedIn, isTrue);
  });

  test('logout clears the token', () async {
    await auth.login('a@mahasiswa.itb.ac.id', 'rahasia123');
    await auth.logout();
    expect(auth.isLoggedIn, isFalse);
    expect(await tokens.read(), isNull);
  });

  test('restore picks up a saved token', () async {
    await tokens.write('saved');
    await auth.restore();
    expect(auth.isLoggedIn, isTrue);
  });

  test('handleUnauthorized drops the session and notifies', () async {
    await auth.login('a@mahasiswa.itb.ac.id', 'rahasia123');
    var notified = 0;
    auth.addListener(() => notified++);

    auth.handleUnauthorized();
    await pumpEventQueue();

    expect(auth.isLoggedIn, isFalse);
    expect(await tokens.read(), isNull);
    expect(notified, greaterThan(0));
  });

  group('validateCampusEmail', () {
    test('rejects other domains', () {
      expect(
        validateCampusEmail('a@gmail.com'),
        'Pakai email @mahasiswa.itb.ac.id atau @ui.ac.id',
      );
      expect(validateCampusEmail('a@mahasiswa.itb.ac.id.evil.com'), isNotNull);
      expect(validateCampusEmail('a@notui.ac.id'), isNotNull);
      expect(validateCampusEmail('@ui.ac.id'), isNotNull);
    });
    test('accepts ITB and UI email in any case', () {
      expect(validateCampusEmail(' A@Mahasiswa.ITB.ac.id '), isNull);
      expect(validateCampusEmail(' A@UI.ac.id '), isNull);
    });
  });
}
