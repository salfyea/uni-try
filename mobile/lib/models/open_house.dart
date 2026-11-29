import 'enums.dart';
import 'json.dart';

/// Satu hari Open House Unit: banyak booth unit dalam satu acara.
class OpenHouse {
  const OpenHouse({
    required this.id,
    required this.title,
    required this.startsAt,
    required this.endsAt,
    required this.location,
    required this.campus,
    required this.booths,
    required this.visited,
    this.boothList = const [],
  });

  final int id;
  final String title;
  final DateTime startsAt;
  final DateTime endsAt;
  final String location;
  final String campus;
  final int booths;

  /// Jumlah booth acara ini yang sudah kamu kunjungi.
  final int visited;

  /// Hanya terisi pada detail acara.
  final List<Booth> boothList;

  bool runningAt(DateTime now) =>
      !now.isBefore(startsAt) && now.isBefore(endsAt);

  factory OpenHouse.fromJson(Json j) => OpenHouse(
    id: j['id'] as int,
    title: j['title'] as String,
    startsAt: parseTime(j['starts_at']),
    endsAt: parseTime(j['ends_at']),
    location: j['location'] as String,
    campus: j['campus'] as String,
    booths: j['booths'] as int,
    visited: j['visited'] as int,
    boothList: [
      for (final b in (j['booth_list'] as List? ?? const []))
        Booth.fromJson(b as Json),
    ],
  );
}

class Booth {
  const Booth({
    required this.id,
    required this.providerId,
    required this.name,
    required this.type,
    required this.category,
    required this.visited,
    required this.interested,
  });

  final int id;
  final int providerId;
  final String name;
  final OrganizerType type;
  final String category;
  final bool visited;

  /// Kamu sendiri yang memilih agar unit ini boleh melihat emailmu.
  final bool interested;

  Booth copyWith({bool? visited, bool? interested}) => Booth(
    id: id,
    providerId: providerId,
    name: name,
    type: type,
    category: category,
    visited: visited ?? this.visited,
    interested: interested ?? this.interested,
  );

  factory Booth.fromJson(Json j) {
    final provider = j['provider'] as Json;
    return Booth(
      id: j['id'] as int,
      providerId: provider['id'] as int,
      name: provider['name'] as String,
      type: fromWire(OrganizerType.values, provider['type']),
      category: (j['category'] as String?) ?? '',
      visited: j['visited'] as bool,
      interested: j['interested'] as bool,
    );
  }
}

/// Stempel booth di Passport.
class BoothVisit {
  const BoothVisit({
    required this.boothId,
    required this.openHouse,
    required this.providerName,
    required this.category,
    required this.visitedAt,
    required this.interested,
  });

  final int boothId;
  final String openHouse;
  final String providerName;
  final String category;
  final DateTime visitedAt;
  final bool interested;

  factory BoothVisit.fromJson(Json j) => BoothVisit(
    boothId: j['booth_id'] as int,
    openHouse: j['open_house'] as String,
    providerName: (j['provider'] as Json)['name'] as String,
    category: (j['category'] as String?) ?? '',
    visitedAt: parseTime(j['visited_at']),
    interested: j['interested'] as bool,
  );
}

/// Hasil memindai QR booth.
typedef BoothScan = ({int boothId, String name, String openHouse});
