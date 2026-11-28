import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/api/api_exception.dart';
import '../../core/state/async_state.dart';
import '../../data/directory_repository.dart';
import '../../models/directory.dart';

enum DirectoryFilter {
  all('Semua'),
  ukm('UKM'),
  hmps('HMPS'),
  other('Lainnya'),
  committee('Kepanitiaan');

  const DirectoryFilter(this.label);
  final String label;
}

/// Pencarian direktori: server mencari, penyaring jenis dilakukan di perangkat.
class DirectoryController extends ChangeNotifier {
  DirectoryController(this._repo) {
    _load();
  }

  static const debounce = Duration(milliseconds: 300);

  final DirectoryRepository _repo;
  DirectoryFilter _filter = DirectoryFilter.all;
  String _query = '';
  Timer? _timer;
  int _request = 0;
  AsyncState<Directory> _state = const AsyncLoading();

  DirectoryFilter get filter => _filter;
  AsyncState<Directory> get state => _state;

  void search(String text) {
    _query = text;
    _timer?.cancel();
    _timer = Timer(debounce, _load);
  }

  void setFilter(DirectoryFilter filter) {
    _filter = filter;
    notifyListeners();
  }

  Future<void> retry() => _load();

  /// Unit yang lolos penyaring jenis.
  List<DirectoryOrg> orgsOf(Directory d) => switch (_filter) {
    DirectoryFilter.all => d.orgs,
    DirectoryFilter.ukm => [
      for (final o in d.orgs)
        if (o.type == 'UKM') o,
    ],
    DirectoryFilter.hmps => [
      for (final o in d.orgs)
        if (o.type == 'HMPS') o,
    ],
    DirectoryFilter.other => [
      for (final o in d.orgs)
        if (o.type != 'UKM' && o.type != 'HMPS') o,
    ],
    DirectoryFilter.committee => const [],
  };

  List<DirectoryCommittee> committeesOf(Directory d) =>
      _filter == DirectoryFilter.all || _filter == DirectoryFilter.committee
      ? d.committees
      : const [];

  Future<void> _load() async {
    final request = ++_request;
    _state = const AsyncLoading();
    notifyListeners();
    AsyncState<Directory> next;
    try {
      next = AsyncData(await _repo.search(_query));
    } catch (e) {
      next = AsyncFailure(errorMessage(e));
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
