import 'activity.dart';
import 'enums.dart';
import 'json.dart';
import 'session.dart';

class Booking {
  const Booking({
    required this.session,
    required this.activity,
    required this.status,
    required this.reflectionDone,
    this.attendedAt,
  });

  final Session session;
  final Activity activity;
  final BookingStatus status;
  final bool reflectionDone;
  final DateTime? attendedAt;

  factory Booking.fromJson(Json j) => Booking(
    session: Session.fromJson(j['session'] as Json),
    activity: Activity.fromJson(j['activity'] as Json),
    status: fromWire(BookingStatus.values, j['status']),
    reflectionDone: j['reflection_done'] as bool,
    attendedAt: parseTimeOrNull(j['attended_at']),
  );
}
