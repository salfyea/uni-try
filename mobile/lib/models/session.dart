import 'enums.dart';
import 'json.dart';

class Session {
  const Session({
    required this.id,
    required this.activityId,
    required this.startsAt,
    required this.endsAt,
    required this.campus,
    required this.location,
    required this.facilitator,
    required this.status,
    this.capacity,
    this.remaining,
    this.cancelReason,
  });

  final int id;
  final int activityId;
  final DateTime startsAt;
  final DateTime endsAt;
  final Campus campus;
  final String location;
  final String facilitator;
  final SessionStatus status;
  final int? capacity;
  final int? remaining;
  final String? cancelReason;

  bool get isUnlimited => capacity == null;
  bool get isFull => remaining == 0;
  bool get isCancelled => status == SessionStatus.cancelled;

  /// Jendela check-in mengikuti PRD: 15 menit sebelum mulai sampai 30 menit setelah selesai.
  bool isCheckinOpen(DateTime now) =>
      !now.isBefore(startsAt.subtract(const Duration(minutes: 15))) &&
      !now.isAfter(endsAt.add(const Duration(minutes: 30)));

  factory Session.fromJson(Json j) => Session(
    id: j['id'] as int,
    activityId: j['activity_id'] as int,
    startsAt: parseTime(j['starts_at']),
    endsAt: parseTime(j['ends_at']),
    campus: fromWire(Campus.values, j['campus']),
    location: j['location'] as String,
    facilitator: j['facilitator'] as String,
    status: fromWire(SessionStatus.values, j['status']),
    capacity: j['capacity'] as int?,
    remaining: j['remaining'] as int?,
    cancelReason: j['cancel_reason'] as String?,
  );
}
