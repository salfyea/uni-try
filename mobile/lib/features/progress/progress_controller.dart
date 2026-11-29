import 'package:flutter/foundation.dart';

import '../../app.dart';
import '../../core/api/api_exception.dart';
import '../../core/state/async_state.dart';
import '../auth/auth_controller.dart';
import 'progress.dart';

/// Memuat kehadiran dan booking sekali, dipakai bersama oleh Beranda, Passport, dan Profil.
class ProgressController extends ChangeNotifier {
  ProgressController(this._repos, this._clock, {required this.hasProfile});

  final Repositories _repos;
  final Clock _clock;
  final bool Function() hasProfile;

  AsyncState<Progress> _state = const AsyncLoading();
  bool _loading = false;

  AsyncState<Progress> get state => _state;
  Progress get progress => switch (_state) {
    AsyncData(:final value) => value,
    _ => Progress.empty,
  };

  void follow(AuthController auth) {
    var wasIn = auth.isLoggedIn;
    auth.addListener(() {
      if (wasIn && !auth.isLoggedIn) {
        _state = const AsyncLoading();
        notifyListeners();
      }
      wasIn = auth.isLoggedIn;
    });
  }

  /// Dipanggil saat layar dibuka; memuat ulang agar angka tetap segar.
  Future<void> load() async {
    if (_loading) return;
    _loading = true;
    try {
      final (stamps, bookings, trials) = await (
        _repos.passport.stamps(),
        _repos.bookings.mine(),
        _repos.trials.attempts(),
      ).wait;
      _state = AsyncData(
        computeProgress(
          stamps: stamps,
          bookings: bookings,
          now: _clock(),
          hasProfile: hasProfile(),
          trials: trials.length,
        ),
      );
    } catch (e) {
      // Gagal memuat tidak boleh menghapus angka yang sudah ada.
      if (_state is! AsyncData) _state = AsyncFailure(errorMessage(e));
    } finally {
      _loading = false;
    }
    notifyListeners();
  }
}
