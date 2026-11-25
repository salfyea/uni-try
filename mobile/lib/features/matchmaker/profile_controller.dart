import 'package:flutter/foundation.dart';

import '../../core/api/api_exception.dart';
import '../../core/state/async_state.dart';
import '../../data/profile_repository.dart';
import '../../models/profile.dart';
import '../../models/tag.dart';
import '../auth/auth_controller.dart';

class ProfileController extends ChangeNotifier {
  ProfileController(this._repo);

  final ProfileRepository _repo;

  AsyncState<Profile?> _state = const AsyncLoading();
  AsyncState<List<Tag>> _tags = const AsyncLoading();

  AsyncState<Profile?> get state => _state;
  AsyncState<List<Tag>> get tags => _tags;
  Profile? get profile => switch (_state) {
    AsyncData(:final value) => value,
    _ => null,
  };
  bool get hasProfile => profile != null;

  /// Hanya true bila server sudah menjawab "belum ada profil", bukan saat memuat atau gagal.
  bool get needsQuiz => _state is AsyncData<Profile?> && profile == null;

  /// Muat profil setiap kali user masuk, kosongkan saat keluar.
  void follow(AuthController auth) {
    void sync() => auth.isLoggedIn ? load() : _reset();
    auth.addListener(sync);
    if (auth.isLoggedIn) load();
  }

  Future<void> load() async {
    try {
      _state = AsyncData(await _repo.fetch());
    } on ApiException catch (e) {
      _state = AsyncFailure(e.message);
    }
    notifyListeners();
  }

  /// Dipanggil dari initState layar: tag jarang berubah, jadi cukup dimuat sekali.
  Future<void> ensureTags() async {
    if (_tags is! AsyncData) await loadTags();
  }

  Future<void> loadTags() async {
    // Tanpa notify bila sudah memuat: dipanggil dari initState saat layar sedang dibangun.
    if (_tags is! AsyncLoading) {
      _tags = const AsyncLoading();
      notifyListeners();
    }
    try {
      _tags = AsyncData(await _repo.tags());
    } on ApiException catch (e) {
      _tags = AsyncFailure(e.message);
    }
    notifyListeners();
  }

  Future<bool> save(Profile profile) async {
    try {
      await _repo.save(profile);
      _state = AsyncData(profile);
      notifyListeners();
      return true;
    } on ApiException {
      return false;
    }
  }

  void _reset() {
    _state = const AsyncLoading();
    notifyListeners();
  }
}
