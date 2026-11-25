import 'enums.dart';
import 'json.dart';

class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.sessionId,
    required this.message,
    required this.createdAt,
    required this.read,
  });

  final int id;
  final NotificationKind kind;
  final int sessionId;
  final String message;
  final DateTime createdAt;
  final bool read;

  factory AppNotification.fromJson(Json j) => AppNotification(
    id: j['id'] as int,
    kind: fromWire(NotificationKind.values, j['kind']),
    sessionId: j['session_id'] as int,
    message: j['message'] as String,
    createdAt: parseTime(j['created_at']),
    read: j['read'] as bool,
  );
}
