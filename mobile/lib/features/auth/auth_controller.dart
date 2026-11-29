import '../../core/storage/local_store.dart';

import 'package:flutter/foundation.dart';

import '../../core/api/api_exception.dart';
import '../../core/auth/demo_account.dart';
import '../../core/auth/token_store.dart';
import '../../data/auth_repository.dart';

const _campusDomains = ['@mahasiswa.itb.ac.id', '@ui.ac.id'];

String normalizeEmail(String email) => email.trim().toLowerCase();

String? validateCampusEmail(String email) {
  final e = normalizeEmail(email);
  final accepted = _campusDomains.any(
    (domain) => e.endsWith(domain) && e.length > domain.length,
  );
  return accepted ? null : 'Pakai email ${_campusDomains.join(' atau ')}';
}

class AuthController extends ChangeNotifier {
  AuthController(this._repo, this._tokens, {this._demo, this._local});

  final AuthRepository _repo;
  final TokenStore _tokens;
  final DemoAccount? _demo;
  final LocalStore? _local;

  bool _loggedIn = false;
  bool _busy = false;
  String? _error;
  String? _pendingEmail;

  bool get isLoggedIn => _loggedIn;
  bool get busy => _busy;
  String? get error => _error;
  String? get pendingEmail => _pendingEmail;

  Future<void> restore() async {
    _loggedIn = await _tokens.read() != null;
    notifyListeners();
  }

  /// Akun yang belum diverifikasi (403) diarahkan ke layar OTP dengan email yang sama.
  Future<bool> login(String email, String password) => _run(() async {
    final e = normalizeEmail(email);
    try {
      await _signIn(await _repo.login(e, password));
    } on ApiException catch (err) {
      _pendingEmail =
          err.status == 403 &&
              !err.message.toLowerCase().contains('persetujuan')
          ? e
          : null;
      rethrow;
    }
  });

  Future<bool> register(String email, String password) => _run(() async {
    final e = normalizeEmail(email);
    await _repo.register(e, password);
    _pendingEmail = e;
  });

  Future<bool> resendOtp() => _run(() async {
    final email = _pendingEmail;
    if (email == null) {
      throw const ApiException('Daftar dulu sebelum meminta kode.');
    }
    await _repo.resendOtp(email);
  });

  Future<bool> verify(String code) => _run(() async {
    final email = _pendingEmail;
    if (email == null) {
      throw const ApiException('Daftar dulu sebelum verifikasi.');
    }
    await _signIn(await _repo.verify(email, code.trim()));
    _pendingEmail = null;
  });

  /// Akun demo untuk layar masuk: dari konfigurasi build, atau bawaan di mode data contoh.
  DemoAccount? get demo =>
      _demo ??
      (_repo is FakeAuthRepository
          ? const DemoAccount(
              FakeAuthRepository.demoEmail,
              FakeAuthRepository.demoPassword,
            )
          : null);

  Future<bool> loginWithSsoItb([
    String email = '13521000@mahasiswa.itb.ac.id',
  ]) => _run(() async {
    await _signIn(await _repo.loginWithSsoItb(normalizeEmail(email)));
  });

  Future<bool> loginWithSsoTicket(String ticket, String service) =>
      _run(() async {
        await _signIn(await _repo.verifySsoTicket(ticket, service));
      });

  Future<bool> withdrawConsent() => _run(() async {
    await _repo.withdrawConsent();
    _pendingEmail = null;
    await _dropSession();
  });

  Future<bool> deleteAccount(String password) => _run(() async {
    await _repo.deleteAccount(password);
    _pendingEmail = null;
    await _dropSession();
  });

  Future<bool> requestDeletionCode(String email, String password) =>
      _run(() => _repo.requestDeletionCode(normalizeEmail(email), password));

  Future<bool> confirmDeletion(String email, String password, String code) =>
      _run(
        () =>
            _repo.confirmDeletion(normalizeEmail(email), password, code.trim()),
      );

  Future<void> logout() async {
    try {
      // Server yang sedang bangun tidak boleh menahan user keluar.
      await _repo.logout().timeout(const Duration(seconds: 5));
    } catch (_) {
      // Token lokal tetap dihapus walau server gagal dihubungi.
    }
    await _dropSession();
  }

  void handleUnauthorized() => _dropSession();

  /// Dipanggil saat layar auth dibuka; tanpa notify karena layar belum dibangun.
  void clearError() => _error = null;

  Future<void> _signIn(String token) async {
    await _tokens.write(token);
    _loggedIn = true;
  }

  Future<void> _dropSession() async {
    await _tokens.clear();
    // Pengguna berikutnya di HP yang sama tidak boleh melihat data akun ini.
    for (final key in userDataKeys) {
      await _local?.remove(key);
    }
    _loggedIn = false;
    notifyListeners();
  }

  Future<bool> _run(Future<void> Function() action) async {
    if (_busy) return false;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await action();
      return true;
    } catch (e) {
      _error = errorMessage(e);
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
