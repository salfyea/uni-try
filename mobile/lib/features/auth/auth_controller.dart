import 'package:flutter/foundation.dart';

import '../../core/api/api_exception.dart';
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
  AuthController(this._repo, this._tokens);

  final AuthRepository _repo;
  final TokenStore _tokens;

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
      if (err.status == 403) _pendingEmail = e;
      rethrow;
    }
  });

  Future<bool> register(String email, String password) => _run(() async {
    final e = normalizeEmail(email);
    await _repo.register(e, password);
    _pendingEmail = e;
  });

  Future<bool> verify(String code) => _run(() async {
    final email = _pendingEmail;
    if (email == null) {
      throw const ApiException('Daftar dulu sebelum verifikasi.');
    }
    await _signIn(await _repo.verify(email, code.trim()));
    _pendingEmail = null;
  });

  bool get supportsDemoSso => _repo is FakeAuthRepository;

  Future<bool> loginWithSsoItb([
    String email = '13521000@mahasiswa.itb.ac.id',
  ]) => _run(() async {
    await _signIn(await _repo.loginWithSsoItb(normalizeEmail(email)));
  });

  Future<bool> loginWithSsoTicket(String ticket, String service) =>
      _run(() async {
        await _signIn(await _repo.verifySsoTicket(ticket, service));
      });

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
