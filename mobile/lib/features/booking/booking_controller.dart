import 'package:flutter/foundation.dart';

import '../../core/api/api_exception.dart';
import '../../data/booking_repository.dart';

enum BookOutcome { ok, failed, ignored }

/// Hasil mengantre atau keluar antrean.
enum WaitlistOutcome { ok, failed, ignored }

class BookingController extends ChangeNotifier {
  BookingController(this._repo);

  final BookingRepository _repo;
  bool _busy = false;
  String? _error;

  bool get busy => _busy;
  String? get error => _error;

  /// Mengantre atau keluar antrean. Tap kedua selama request berjalan diabaikan.
  Future<WaitlistOutcome> setWaiting(
    int sessionId, {
    required bool waiting,
  }) async {
    if (_busy) return WaitlistOutcome.ignored;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      if (waiting) {
        await _repo.joinWaitlist(sessionId);
      } else {
        await _repo.leaveWaitlist(sessionId);
      }
      return WaitlistOutcome.ok;
    } catch (e) {
      _error = errorMessage(e);
      return WaitlistOutcome.failed;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Tap kedua selama request pertama berjalan diabaikan agar tidak booking ganda.
  Future<BookOutcome> book(int sessionId) async {
    if (_busy) return BookOutcome.ignored;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await _repo.book(sessionId);
      return BookOutcome.ok;
    } catch (e) {
      _error = errorMessage(e);
      return BookOutcome.failed;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
