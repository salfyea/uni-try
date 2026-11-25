import 'activity.dart';
import 'enums.dart';
import 'json.dart';

/// Penyelenggara (UKM atau komunitas). Bukan "Provider" agar tidak bentrok dengan package:provider.
class Organizer {
  const Organizer({
    required this.id,
    required this.type,
    required this.name,
    required this.description,
    required this.category,
    this.coverUrl,
    this.joinUrl,
    this.oprecUntil,
    this.activities = const [],
  });

  final int id;
  final OrganizerType type;
  final String name;
  final String description;
  final String category;
  final String? coverUrl;
  final String? joinUrl;
  final DateTime? oprecUntil;
  final List<Activity> activities;

  /// Hanya tautan web yang boleh dibuka; nilai ini diisi penyelenggara, bukan tim UniTRY.
  Uri? get safeJoinUri {
    final uri = Uri.tryParse(joinUrl ?? '');
    return uri != null &&
            (uri.isScheme('https') || uri.isScheme('http')) &&
            uri.host.isNotEmpty
        ? uri
        : null;
  }

  bool isOprecOpen(DateTime now) =>
      oprecUntil != null && !now.isAfter(oprecUntil!);

  factory Organizer.fromJson(Json j) => Organizer(
    id: j['id'] as int,
    type: fromWire(OrganizerType.values, j['type']),
    name: j['name'] as String,
    description: j['description'] as String,
    category: j['category'] as String,
    coverUrl: j['cover_url'] as String?,
    joinUrl: j['join_url'] as String?,
    oprecUntil: parseTimeOrNull(j['oprec_until']),
    activities: [
      for (final a in j['activities'] as List? ?? const [])
        Activity.fromJson(a as Json),
    ],
  );
}
