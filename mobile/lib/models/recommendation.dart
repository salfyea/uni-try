import 'activity.dart';
import 'json.dart';
import 'session.dart';

class Recommendation {
  const Recommendation({
    required this.session,
    required this.activity,
    required this.score,
    required this.reasons,
  });
  final Session session;
  final Activity activity;
  final double score;
  final List<String> reasons;

  factory Recommendation.fromJson(Json j) => Recommendation(
    session: Session.fromJson(j['session'] as Json),
    activity: Activity.fromJson(j['activity'] as Json),
    score: (j['score'] as num).toDouble(),
    reasons: stringList(j['reasons']),
  );
}
