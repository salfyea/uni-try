import '../core/api/api_client.dart';
import '../models/app_notification.dart';
import '../models/json.dart';
import '../models/passport_stamp.dart';
import 'mock/mock_store.dart';

abstract class PassportRepository {
  Future<List<PassportStamp>> stamps();
  Future<List<AppNotification>> notifications();
  Future<void> markRead(int id);
}

List<AppNotification> _notifications(Object? json) => [
  for (final n in json as List) AppNotification.fromJson(n as Json),
];

class HttpPassportRepository implements PassportRepository {
  HttpPassportRepository(this._api);
  final ApiClient _api;

  @override
  Future<void> markRead(int id) => _api.put('/api/me/notifications/$id/read');

  @override
  Future<List<PassportStamp>> stamps() async => [
    for (final s in await _api.get('/api/me/passport') as List)
      PassportStamp.fromJson(s as Json),
  ];

  @override
  Future<List<AppNotification>> notifications() async =>
      _notifications(await _api.get('/api/me/notifications'));
}

/// Passport adalah tampilan dari kehadiran terverifikasi, bukan data terpisah.
class FakePassportRepository implements PassportRepository {
  FakePassportRepository(this._store);
  final MockStore _store;

  @override
  Future<void> markRead(int id) async {
    final items = (_store.json('notifications') as List).cast<Json>();
    for (final item in items.where((item) => item['id'] == id)) {
      item['read'] = true;
    }
  }

  @override
  Future<List<PassportStamp>> stamps() async {
    final providers = (_store.json('providers') as List).cast<Json>();
    String categoryOf(Object? id) =>
        providers.firstWhere(
              (p) => p['id'] == id,
              orElse: () => const {'category': ''},
            )['category']
            as String;
    return [
      for (final b in (_store.json('bookings') as List).cast<Json>())
        if (b['attended_at'] != null)
          PassportStamp(
            sessionId: b['session']['id'] as int,
            activityTitle: b['activity']['title'] as String,
            providerName: b['activity']['provider']['name'] as String,
            category: categoryOf(b['activity']['provider']['id']),
            attendedAt: parseTime(b['attended_at']),
          ),
    ];
  }

  @override
  Future<List<AppNotification>> notifications() async =>
      _notifications(_store.json('notifications'));
}
