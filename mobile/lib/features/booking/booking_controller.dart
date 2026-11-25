import 'package:flutter/foundation.dart';

import '../../core/api/api_exception.dart';
import '../../data/booking_repository.dart';

enum BookOutcome { ok, failed, ignored }

class BookingController extends ChangeNotifier {
  BookingController(this._repo);

  final BookingRepository _repo;
  bool _busy = false;
  String? _error;

  bool get busy => _busy;
  String? get error => _error;

  /// Tap kedua selama request pertama berjalan diabaikan agar tidak booking ganda.
  Future<BookOutcome> book(int sessionId) async {
    if (_busy) return BookOutcome.ignored;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await _repo.book(sessionId);
      return BookOutcome.ok;
    } on ApiException catch (e) {
      _error = e.message;
      return BookOutcome.failed;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
