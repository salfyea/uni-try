import '../core/api/api_client.dart';
import '../models/json.dart';
import '../models/profile.dart';
import '../models/tag.dart';
import 'mock/mock_store.dart';

abstract class ProfileRepository {
  Future<Profile?> fetch();
  Future<void> save(Profile profile);
  Future<List<Tag>> tags();
}

class HttpProfileRepository implements ProfileRepository {
  HttpProfileRepository(this._api);
  final ApiClient _api;

  @override
  Future<Profile?> fetch() async {
    final json = await _api.get('/api/me/profile');
    return json == null ? null : Profile.fromJson(json as Json);
  }

  @override
  Future<void> save(Profile profile) =>
      _api.put('/api/me/profile', body: profile.toJson());

  @override
  Future<List<Tag>> tags() async => [
    for (final t in await _api.get('/api/tags') as List)
      Tag.fromJson(t as Json),
  ];
}

class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository(this._store);
  final MockStore _store;

  @override
  Future<Profile?> fetch() async {
    final json = _store.json('profile');
    return json == null ? null : Profile.fromJson(json as Json);
  }

  @override
  Future<void> save(Profile profile) async =>
      _store.put('profile', profile.toJson());

  @override
  Future<List<Tag>> tags() async => [
    for (final t in _store.json('tags') as List) Tag.fromJson(t as Json),
  ];
}
