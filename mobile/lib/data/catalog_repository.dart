import '../core/api/api_client.dart';
import '../core/api/api_exception.dart';
import '../core/clock.dart';
import '../models/activity.dart';
import '../models/enums.dart';
import '../models/json.dart';
import '../models/oprec.dart';
import '../models/organizer.dart';
import 'mock/mock_store.dart';

abstract class CatalogRepository {
  Future<List<Activity>> activities({
    ActivityKind? kind,
    String? q,
    String? tag,
    ActivityLevel? level,
    Campus? campus,
  });
  Future<Activity> activity(int id);
  Future<Organizer> organizer(int id);
  Future<void> logView(int activityId);
  Future<void> report(int activityId, String reason);

  /// Penyelenggara yang rekrutmennya masih dibuka, tenggat terdekat dulu.
  Future<List<OprecItem>> openRecruitments();
}

List<Activity> _activities(Object? json) => [
  for (final a in json as List) Activity.fromJson(a as Json),
];

class HttpCatalogRepository implements CatalogRepository {
  HttpCatalogRepository(this._api);
  final ApiClient _api;

  @override
  Future<List<Activity>> activities({
    ActivityKind? kind,
    String? q,
    String? tag,
    ActivityLevel? level,
    Campus? campus,
  }) async {
    final query = {
      'kind': ?kind?.wire,
      'q': ?(q == null || q.trim().isEmpty ? null : q.trim()),
      'tag': ?tag,
      'level': ?level?.wire,
      'campus': ?campus?.wire,
    };
    return _activities(
      await _api.get('/api/activities', query: query.isEmpty ? null : query),
    );
  }

  @override
  Future<Activity> activity(int id) async =>
      Activity.fromJson(await _api.get('/api/activities/$id') as Json);

  @override
  Future<Organizer> organizer(int id) async =>
      Organizer.fromJson(await _api.get('/api/providers/$id') as Json);

  @override
  Future<void> logView(int activityId) => _api.post(
    '/api/events',
    body: {'type': 'view_activity', 'activity_id': activityId},
  );

  @override
  Future<void> report(int activityId, String reason) => _api.post(
    '/api/reports',
    body: {'activity_id': activityId, 'reason': reason},
  );

  @override
  Future<List<OprecItem>> openRecruitments() async => [
    for (final item in await _api.get('/api/oprec') as List)
      OprecItem.fromJson(item as Json),
  ];
}

class FakeCatalogRepository implements CatalogRepository {
  FakeCatalogRepository(this._store, {this._clock = DateTime.now});
  final MockStore _store;
  final Clock _clock;

  List<Activity> get _all => _activities(_store.json('activities'));

  @override
  Future<List<Activity>> activities({
    ActivityKind? kind,
    String? q,
    String? tag,
    ActivityLevel? level,
    Campus? campus,
  }) async {
    final text = q?.trim().toLowerCase() ?? '';
    return _all
        .where((a) => kind == null || a.kind == kind)
        .where((a) => level == null || a.level == level)
        .where((a) => tag == null || a.tags.contains(tag))
        .where(
          (a) => campus == null || a.sessions.any((s) => s.campus == campus),
        )
        .where(
          (a) =>
              text.isEmpty ||
              '${a.title} ${a.description}'.toLowerCase().contains(text),
        )
        .toList();
  }

  @override
  Future<Activity> activity(int id) async => _all.firstWhere(
    (a) => a.id == id,
    orElse: () =>
        throw const ApiException('Kegiatan tidak ditemukan', status: 404),
  );

  @override
  Future<Organizer> organizer(int id) async {
    final json = (_store.json('providers') as List).cast<Json>().firstWhere(
      (p) => p['id'] == id,
      orElse: () => throw const ApiException(
        'Penyelenggara tidak ditemukan',
        status: 404,
      ),
    );
    final own = (_store.json('activities') as List).where(
      (a) => a['provider']['id'] == id,
    );
    return Organizer.fromJson({...json, 'activities': own.toList()});
  }

  @override
  Future<void> logView(int activityId) async =>
      _append('events', {'type': 'view_activity', 'activity_id': activityId});

  @override
  Future<List<OprecItem>> openRecruitments() async {
    final now = _clock().toUtc();
    final items =
        [
            for (final p in (_store.json('providers') as List).cast<Json>())
              if (p['oprec_until'] != null)
                OprecItem.fromJson({
                  'provider': {
                    'id': p['id'],
                    'name': p['name'],
                    'type': p['type'],
                  },
                  'category': p['category'],
                  'join_url': p['join_url'],
                  'oprec_until': p['oprec_until'],
                }),
          ].where((i) => !i.until.isBefore(now)).toList()
          ..sort((a, b) => a.until.compareTo(b.until));
    return items;
  }

  @override
  Future<void> report(int activityId, String reason) async =>
      _append('reports', {'activity_id': activityId, 'reason': reason});

  void _append(String key, Json item) =>
      _store.put(key, [...(_store.json(key) as List? ?? const []), item]);
}
