import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/api/api_exception.dart';
import '../../core/state/async_state.dart';
import '../../data/catalog_repository.dart';
import '../../models/activity.dart';
import '../../models/enums.dart';

class ExploreController extends ChangeNotifier {
  ExploreController(this._repo, {required this._campus}) {
    _load();
  }

  static const debounce = Duration(milliseconds: 300);

  final CatalogRepository _repo;
  ActivityKind? _kind;
  Campus _campus;
  String _query = '';
  Timer? _timer;
  int _request = 0;
  AsyncState<List<Activity>> _state = const AsyncLoading();

  ActivityKind? get kind => _kind;
  Campus get campus => _campus;
  AsyncState<List<Activity>> get state => _state;

  void search(String text) {
    _query = text;
    _timer?.cancel();
    _timer = Timer(debounce, _load);
  }

  void setKind(ActivityKind? kind) {
    _kind = kind;
    _load();
  }

  void setCampus(Campus campus) {
    _campus = campus;
    _load();
  }

  Future<void> retry() => _load();

  Future<void> _load() async {
    final request = ++_request;
    _state = const AsyncLoading();
    notifyListeners();
    AsyncState<List<Activity>> next;
    try {
      next = AsyncData(
        await _repo.activities(kind: _kind, q: _query, campus: _campus),
      );
    } on ApiException catch (e) {
      next = AsyncFailure(e.message);
    }
    // Jawaban lama yang datang terlambat tidak boleh menimpa hasil pencarian terbaru.
    if (request != _request) return;
    _state = next;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
