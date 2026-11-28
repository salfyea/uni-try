abstract interface class Wire {
  String get wire;
}

T fromWire<T extends Wire>(List<T> values, Object? raw) => values.firstWhere(
  (v) => v.wire == raw,
  orElse: () => throw FormatException('Nilai tidak dikenal: $raw'),
);

enum TagKind implements Wire {
  interest('interest'),
  goal('goal');

  const TagKind(this.wire);
  @override
  final String wire;
}

enum ExperienceLevel implements Wire {
  beginner('beginner'),
  intermediate('intermediate'),
  advanced('advanced');

  const ExperienceLevel(this.wire);
  @override
  final String wire;
}

enum Campus implements Wire {
  ganesha('ganesha'),
  jatinangor('jatinangor'),
  cirebon('cirebon');

  const Campus(this.wire);
  @override
  final String wire;
}

enum PartOfDay implements Wire {
  pagi('pagi'),
  siang('siang'),
  sore('sore'),
  malam('malam');

  const PartOfDay(this.wire);
  @override
  final String wire;
}

enum FormatPref implements Wire {
  smallGroup('small_group'),
  largeGroup('large_group'),
  offline('offline'),
  online('online');

  const FormatPref(this.wire);
  @override
  final String wire;
}

enum OrganizerType implements Wire {
  ukm('ukm'),
  community('community');

  const OrganizerType(this.wire);
  @override
  final String wire;
}

enum ActivityKind implements Wire {
  sprint('sprint'),
  meetup('meetup');

  const ActivityKind(this.wire);
  @override
  final String wire;
}

enum ActivityLevel implements Wire {
  beginner('beginner'),
  all('all'),
  intermediate('intermediate');

  const ActivityLevel(this.wire);
  @override
  final String wire;
}

enum SessionStatus implements Wire {
  published('published'),
  cancelled('cancelled');

  const SessionStatus(this.wire);
  @override
  final String wire;
}

enum BookingStatus implements Wire {
  booked('booked'),
  cancelled('cancelled');

  const BookingStatus(this.wire);
  @override
  final String wire;
}

enum NotificationKind implements Wire {
  cancelled('cancelled'),
  changed('changed'),
  reminder('reminder'),
  promoted('promoted');

  const NotificationKind(this.wire);
  @override
  final String wire;
}

enum NextStep implements Wire {
  join('join'),
  anotherSession('another_session'),
  explore('explore'),
  undecided('undecided'),
  comeAgain('come_again');

  const NextStep(this.wire);
  @override
  final String wire;
}
