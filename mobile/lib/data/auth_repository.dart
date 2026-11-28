import '../core/api/api_client.dart';
import '../core/api/api_exception.dart';

const consentVersion = '2026-11-v1';

abstract class AuthRepository {
  Future<void> register(String email, String password);
  Future<String> verify(String email, String code);
  Future<void> resendOtp(String email);
  Future<void> withdrawConsent();
  Future<void> deleteAccount(String password);
  Future<void> requestDeletionCode(String email, String password);
  Future<void> confirmDeletion(String email, String password, String code);
  Future<String> login(String email, String password);
  Future<String> loginWithSsoItb(String email);
  Future<String> verifySsoTicket(String ticket, String service);
  Future<void> logout();
}

class HttpAuthRepository implements AuthRepository {
  HttpAuthRepository(this._api);
  final ApiClient _api;

  @override
  Future<void> register(String email, String password) => _api.post(
    '/api/auth/register',
    body: {
      'email': email,
      'password': password,
      'consent_version': consentVersion,
    },
  );

  @override
  Future<void> resendOtp(String email) =>
      _api.post('/api/auth/resend-otp', body: {'email': email});

  @override
  Future<String> verify(String email, String code) async =>
      (await _api.post(
            '/api/auth/verify',
            body: {'email': email, 'code': code},
          ))['token']
          as String;

  @override
  Future<String> login(String email, String password) async =>
      (await _api.post(
            '/api/auth/login',
            body: {'email': email, 'password': password},
          ))['token']
          as String;

  @override
  Future<String> loginWithSsoItb(String email) async =>
      throw const ApiException('Masuk dengan email kampus dan kata sandi.');

  @override
  Future<String> verifySsoTicket(String ticket, String service) async =>
      (await _api.post(
            '/api/auth/sso/itb/verify',
            body: {'ticket': ticket, 'service': service},
          ))['token']
          as String;

  @override
  Future<void> withdrawConsent() => _api.delete('/api/me/consent');

  @override
  Future<void> deleteAccount(String password) => _api.delete(
    '/api/me/account',
    body: {'password': password},
    expireSession: false,
  );

  @override
  Future<void> requestDeletionCode(String email, String password) => _api.post(
    '/api/auth/deletion-otp',
    body: {'email': email, 'password': password},
  );

  @override
  Future<void> confirmDeletion(String email, String password, String code) =>
      _api.post(
        '/api/auth/delete-account',
        body: {'email': email, 'password': password, 'code': code},
      );

  @override
  Future<void> logout() => _api.post('/api/auth/logout');
}

class FakeAuthRepository implements AuthRepository {
  static const demoCode = '123456';

  /// Akun demo untuk mode data contoh; kata sandi apa pun berpanjang 8 atau lebih diterima.
  /// Emailnya sama dengan akun demo di server.
  static const demoEmail = 'demo@mahasiswa.itb.ac.id';
  static const demoPassword = 'demo12345';

  @override
  Future<void> resendOtp(String email) async {}

  @override
  Future<void> register(String email, String password) async {
    if (password.length < 8) {
      throw const ApiException('Kata sandi minimal 8 karakter', status: 400);
    }
  }

  @override
  Future<String> verify(String email, String code) async {
    if (code != demoCode) {
      throw const ApiException('Kode salah atau kedaluwarsa', status: 400);
    }
    return 'mock-token';
  }

  @override
  Future<String> login(String email, String password) async {
    if (email.startsWith('belum@')) {
      throw const ApiException('akun belum diverifikasi', status: 403);
    }
    if (password.length < 8) {
      throw const ApiException('email atau kata sandi salah', status: 400);
    }
    return 'mock-token';
  }

  @override
  Future<String> loginWithSsoItb(String email) async => 'mock-token';

  @override
  Future<String> verifySsoTicket(String ticket, String service) async =>
      'mock-token';

  @override
  Future<void> withdrawConsent() async {}

  @override
  Future<void> deleteAccount(String password) async {}

  @override
  Future<void> requestDeletionCode(String email, String password) async {}

  @override
  Future<void> confirmDeletion(
    String email,
    String password,
    String code,
  ) async {
    await verify(email, code);
  }

  @override
  Future<void> logout() async {}
}
