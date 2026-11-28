import 'activity.dart';
import 'json.dart';
import 'session.dart';

/// Satu antrean milikmu: sesi penuh yang kamu tunggu dan posisimu (1 = terdepan).
class WaitlistEntry {
  const WaitlistEntry({
    required this.session,
    required this.activity,
    required this.position,
  });

  final Session session;
  final Activity activity;
  final int position;

  factory WaitlistEntry.fromJson(Json j) => WaitlistEntry(
    session: Session.fromJson(j['session'] as Json),
    activity: Activity.fromJson(j['activity'] as Json),
    position: j['position'] as int,
  );
}
