import 'package:flutter/foundation.dart';

import '../api/api_exception.dart';
import 'async_state.dart';

/// Controller sederhana untuk layar yang hanya memuat satu sumber data.
class Loader<T> extends ChangeNotifier {
  Loader(this._fetch);

  final Future<T> Function() _fetch;
  AsyncState<T> _state = const AsyncLoading();

  AsyncState<T> get state => _state;

  Future<void> load() async {
    if (_state is! AsyncLoading) {
      _state = const AsyncLoading();
      notifyListeners();
    }
    try {
      _state = AsyncData(await _fetch());
    } on ApiException catch (e) {
      _state = AsyncFailure(e.message);
    }
    notifyListeners();
  }
}
