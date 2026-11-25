import 'enums.dart';
import 'json.dart';

class Slot {
  const Slot({required this.weekday, required this.part});
  final int weekday;
  final PartOfDay part;

  factory Slot.fromJson(Json j) => Slot(
    weekday: j['weekday'] as int,
    part: fromWire(PartOfDay.values, j['part']),
  );
  Json toJson() => {'weekday': weekday, 'part': part.wire};

  @override
  bool operator ==(Object other) =>
      other is Slot && other.weekday == weekday && other.part == part;
  @override
  int get hashCode => Object.hash(weekday, part);
}

class Profile {
  const Profile({
    required this.interests,
    required this.goals,
    required this.experienceLevel,
    required this.campus,
    required this.maxDurationMin,
    required this.formatPrefs,
    required this.slots,
  });

  final List<String> interests;
  final List<String> goals;
  final ExperienceLevel experienceLevel;
  final Campus campus;
  final int maxDurationMin;
  final List<FormatPref> formatPrefs;
  final List<Slot> slots;

  factory Profile.fromJson(Json j) => Profile(
    interests: stringList(j['interests']),
    goals: stringList(j['goals']),
    experienceLevel: fromWire(ExperienceLevel.values, j['experience_level']),
    campus: fromWire(Campus.values, j['campus']),
    maxDurationMin: j['max_duration_min'] as int,
    formatPrefs: [
      for (final f in j['format_prefs'] as List) fromWire(FormatPref.values, f),
    ],
    slots: [for (final s in j['slots'] as List) Slot.fromJson(s as Json)],
  );

  Json toJson() => {
    'interests': interests,
    'goals': goals,
    'experience_level': experienceLevel.wire,
    'campus': campus.wire,
    'max_duration_min': maxDurationMin,
    'format_prefs': [for (final f in formatPrefs) f.wire],
    'slots': [for (final s in slots) s.toJson()],
  };
}
