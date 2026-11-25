import '../core/api/api_client.dart';
import '../models/json.dart';
import '../models/recommendation.dart';
import 'mock/mock_store.dart';

abstract class RecommendationRepository {
  Future<List<Recommendation>> fetch();
}

List<Recommendation> _parse(Object? json) => [
  for (final r in json as List) Recommendation.fromJson(r as Json),
];

class HttpRecommendationRepository implements RecommendationRepository {
  HttpRecommendationRepository(this._api);
  final ApiClient _api;

  @override
  Future<List<Recommendation>> fetch() async =>
      _parse(await _api.get('/api/me/recommendations'));
}

class FakeRecommendationRepository implements RecommendationRepository {
  FakeRecommendationRepository(this._store);
  final MockStore _store;

  @override
  Future<List<Recommendation>> fetch() async =>
      _parse(_store.json('recommendations'));
}
