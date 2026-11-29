import '../core/api/api_client.dart';
import '../core/api/api_exception.dart';
import '../models/enums.dart';
import '../models/json.dart';
import '../models/open_house.dart';

abstract class OpenHouseRepository {
  /// Acara yang sedang berlangsung atau akan datang.
  Future<List<OpenHouse>> list();
  Future<OpenHouse> detail(int id);

  /// Memindai QR booth; mengulang kode yang sama tidak mengubah apa pun.
  Future<BoothScan> visit(int boothId, String code);

  /// "Tertarik" berarti kamu mengizinkan unit itu melihat emailmu.
  Future<void> setInterest(int boothId, bool interested);
  Future<List<BoothVisit>> myVisits();
}

class HttpOpenHouseRepository implements OpenHouseRepository {
  HttpOpenHouseRepository(this._api);
  final ApiClient _api;

  @override
  Future<List<OpenHouse>> list() async => [
    for (final h in await _api.get('/api/open-houses') as List)
      OpenHouse.fromJson(h as Json),
  ];

  @override
  Future<OpenHouse> detail(int id) async =>
      OpenHouse.fromJson(await _api.get('/api/open-houses/$id') as Json);

  @override
  Future<BoothScan> visit(int boothId, String code) async {
    final json = await _api.post(
      '/api/booths/$boothId/visit',
      body: {'code': code},
    ) as Json;
    final booth = json['booth'] as Json;
    return (
      boothId: booth['id'] as int,
      name: booth['name'] as String,
      openHouse: booth['open_house'] as String,
    );
  }

  @override
  Future<void> setInterest(int boothId, bool interested) => interested
      ? _api.put('/api/booths/$boothId/interest')
      : _api.delete('/api/booths/$boothId/interest');

  @override
  Future<List<BoothVisit>> myVisits() async => [
    for (final v in await _api.get('/api/me/booth-visits') as List)
      BoothVisit.fromJson(v as Json),
  ];
}

/// Satu acara contoh yang selalu berlangsung, dengan tiga booth; semua kode QR dianggap sah
/// selama bukan kosong (QR sungguhan hanya ada di server).
class FakeOpenHouseRepository implements OpenHouseRepository {
  FakeOpenHouseRepository({required this._clock});
  final DateTime Function() _clock;

  static const demoCode = '424242';
  static const _units = [
    (1, 'UKM Robotika (contoh)', 'Teknologi'),
    (2, 'UKM Desain (contoh)', 'Desain'),
    (3, 'Paduan Suara (contoh)', 'Seni'),
  ];
  final _visited = <int, DateTime>{};
  final _interested = <int>{};

  OpenHouse _house({bool withBooths = false}) {
    final now = _clock();
    return OpenHouse(
      id: 1,
      title: 'Open House Unit (contoh)',
      startsAt: now.subtract(const Duration(hours: 2)),
      endsAt: now.add(const Duration(hours: 5)),
      location: 'Plaza Widya Nusantara (contoh)',
      campus: 'ganesha',
      booths: _units.length,
      visited: _visited.length,
      boothList: withBooths
          ? [
              for (final (id, name, category) in _units)
                Booth(
                  id: id,
                  providerId: id,
                  name: name,
                  type: OrganizerType.ukm,
                  category: category,
                  visited: _visited.containsKey(id),
                  interested: _interested.contains(id),
                ),
            ]
          : const [],
    );
  }

  @override
  Future<List<OpenHouse>> list() async => [_house()];

  @override
  Future<OpenHouse> detail(int id) async {
    if (id != 1) {
      throw const ApiException('Open House tidak ditemukan.', status: 404);
    }
    return _house(withBooths: true);
  }

  @override
  Future<BoothScan> visit(int boothId, String code) async {
    final unit = _units.where((u) => u.$1 == boothId).firstOrNull;
    if (unit == null) {
      throw const ApiException('Booth tidak ditemukan.', status: 404);
    }
    if (code != demoCode) {
      throw const ApiException('Kode QR tidak valid.', status: 400);
    }
    _visited.putIfAbsent(boothId, _clock);
    return (boothId: boothId, name: unit.$2, openHouse: _house().title);
  }

  @override
  Future<void> setInterest(int boothId, bool interested) async {
    if (!_visited.containsKey(boothId)) {
      throw const ApiException(
        'Pindai QR booth dulu sebelum menyatakan tertarik.',
        status: 409,
      );
    }
    interested ? _interested.add(boothId) : _interested.remove(boothId);
  }

  @override
  Future<List<BoothVisit>> myVisits() async => [
    for (final e
        in _visited.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value)))
      BoothVisit(
        boothId: e.key,
        openHouse: _house().title,
        providerName: _units.firstWhere((u) => u.$1 == e.key).$2,
        category: _units.firstWhere((u) => u.$1 == e.key).$3,
        visitedAt: e.value,
        interested: _interested.contains(e.key),
      ),
  ];
}
