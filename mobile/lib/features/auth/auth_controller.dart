import 'package:flutter/foundation.dart';

import '../../core/api/api_exception.dart';
import '../../core/auth/token_store.dart';
import '../../data/auth_repository.dart';

const _itbDomain = '@mahasiswa.itb.ac.id';

String normalizeEmail(String email) => email.trim().toLowerCase();

String? validateItbEmail(String email) {
  final e = normalizeEmail(email);
  return e.endsWith(_itbDomain) && e.length > _itbDomain.length
      ? null
      : 'Pakai email $_itbDomain';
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

  Future<bool> login(String email, String password) => _run(
    () async => _signIn(await _repo.login(normalizeEmail(email), password)),
  );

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

  Future<void> logout() async {
    try {
      await _repo.logout();
    } on ApiException {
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
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
