import '../core/api/api_client.dart';
import '../models/directory.dart';
import '../models/json.dart';
import 'mock/mock_store.dart';

abstract class DirectoryRepository {
  /// Daftar unit dan kepanitiaan ITB; [q] kosong berarti semuanya.
  Future<Directory> search(String q);
}

class HttpDirectoryRepository implements DirectoryRepository {
  HttpDirectoryRepository(this._api);
  final ApiClient _api;

  @override
  Future<Directory> search(String q) async {
    final text = q.trim();
    return Directory.fromJson(
      await _api.get(
        '/api/itb-catalog',
        query: text.isEmpty ? null : {'q': text},
      ) as Json,
    );
  }
}

class FakeDirectoryRepository implements DirectoryRepository {
  FakeDirectoryRepository(this._store);
  final MockStore _store;

  @override
  Future<Directory> search(String q) async {
    final all = Directory.fromJson(_store.json('itb_catalog') as Json);
    final terms = q
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty);
    bool match(String text) => terms.every(text.contains);
    final orgs = all.orgs.where((o) => match(o.searchText)).toList();
    final committees = all.committees
        .where((c) => match(c.searchText))
        .toList();
    final ids = {
      for (final o in orgs) o.guideId,
      for (final c in committees) c.guideId,
    };
    return Directory(
      orgs: orgs,
      committees: committees,
      guides: {
        for (final e in all.guides.entries)
          if (ids.contains(e.key)) e.key: e.value,
      },
    );
  }
}
