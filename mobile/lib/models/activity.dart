import 'enums.dart';
import 'json.dart';
import 'session.dart';

class OrganizerRef {
  const OrganizerRef({
    required this.id,
    required this.name,
    required this.type,
  });
  final int id;
  final String name;
  final OrganizerType type;

  factory OrganizerRef.fromJson(Json j) => OrganizerRef(
    id: j['id'] as int,
    name: j['name'] as String,
    type: fromWire(OrganizerType.values, j['type']),
  );
}

class Activity {
  const Activity({
    required this.id,
    required this.provider,
    required this.kind,
    required this.title,
    required this.description,
    required this.expectations,
    required this.requirements,
    required this.level,
    required this.durationMin,
    required this.tags,
    required this.cost,
    required this.bringItems,
    required this.dressCode,
    this.sessions = const [],
  });

  final int id;
  final OrganizerRef provider;
  final ActivityKind kind;
  final String title;
  final String description;
  final String expectations;
  final String requirements;
  final ActivityLevel level;
  final int durationMin;
  final List<String> tags;
  final int cost;
  final String bringItems;
  final String dressCode;
  final List<Session> sessions;

  factory Activity.fromJson(Json j) => Activity(
    id: j['id'] as int,
    provider: OrganizerRef.fromJson(j['provider'] as Json),
    kind: fromWire(ActivityKind.values, j['kind']),
    title: j['title'] as String,
    description: j['description'] as String,
    expectations: j['expectations'] as String,
    requirements: j['requirements'] as String,
    level: fromWire(ActivityLevel.values, j['level']),
    durationMin: j['duration_min'] as int,
    tags: stringList(j['tags']),
    cost: j['cost'] as int,
    bringItems: j['bring_items'] as String,
    dressCode: j['dress_code'] as String,
    sessions: [
      for (final s in j['sessions'] as List? ?? const [])
        Session.fromJson(s as Json),
    ],
  );
}
