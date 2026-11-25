import 'json.dart';

class PassportStamp {
  const PassportStamp({
    required this.sessionId,
    required this.activityTitle,
    required this.providerName,
    required this.category,
    required this.attendedAt,
  });

  final int sessionId;
  final String activityTitle;
  final String providerName;
  final String category;
  final DateTime attendedAt;

  factory PassportStamp.fromJson(Json j) => PassportStamp(
    sessionId: j['session_id'] as int,
    activityTitle: j['activity_title'] as String,
    providerName: j['provider_name'] as String,
    category: j['category'] as String,
    attendedAt: parseTime(j['attended_at']),
  );
}
