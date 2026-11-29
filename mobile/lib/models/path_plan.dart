import 'json.dart';

enum PathStepState { open, saved, done, dismissed }

class PathStep {
  const PathStep({
    required this.key,
    required this.kind,
    required this.ref,
    required this.title,
    required this.why,
    required this.verified,
    required this.state,
    this.when,
    this.guideId,
    this.sources = const [],
  });

  final String key;

  /// `activity`, `unit`, `committee`, atau `trial`.
  final String kind;
  final String ref;
  final String title;
  final List<String> why;

  /// Tanggal hanya dari data; `verified` false berarti "perlu konfirmasi".
  final DateTime? when;
  final bool verified;
  final String? guideId;
  final List<String> sources;
  final PathStepState state;

  factory PathStep.fromJson(Json j) => PathStep(
    key: j['key'] as String,
    kind: j['kind'] as String,
    ref: j['ref'] as String,
    title: j['title'] as String,
    why: stringList(j['why']),
    when: parseTimeOrNull(j['when']),
    verified: j['reliability'] == 'terverifikasi',
    guideId: j['guide_id'] as String?,
    sources: stringList(j['sources']),
    state: PathStepState.values.firstWhere(
      (s) => s.name == j['state'],
      orElse: () => PathStepState.open,
    ),
  );
}

class PathStage {
  const PathStage({
    required this.stage,
    required this.title,
    required this.steps,
  });
  final String stage;
  final String title;
  final List<PathStep> steps;
}

class PathPlan {
  const PathPlan({
    required this.stages,
    required this.isFallback,
    required this.stamps,
    required this.reflections,
    required this.trials,
    this.focus,
    this.fromCache = false,
  });

  final List<PathStage> stages;
  final bool isFallback;
  final String? focus;
  final int stamps, reflections, trials;

  /// Diambil dari perangkat karena tidak ada jaringan.
  final bool fromCache;

  /// Tanpa riwayat: hanya ajakan mencoba dulu.
  bool get isStartHere => stamps + reflections + trials == 0;

  List<PathStep> get allSteps => [for (final s in stages) ...s.steps];

  factory PathPlan.fromJson(Json j, {bool fromCache = false}) {
    final basis = j['basis'] as Json;
    return PathPlan(
      stages: [
        for (final s in j['stages'] as List)
          PathStage(
            stage: (s as Json)['stage'] as String,
            title: s['title'] as String,
            steps: [
              for (final x in s['steps'] as List) PathStep.fromJson(x as Json),
            ],
          ),
      ],
      isFallback: j['source'] != 'ai',
      focus: j['focus'] as String?,
      stamps: basis['stamps'] as int,
      reflections: basis['reflections'] as int,
      trials: basis['trials'] as int,
      fromCache: fromCache,
    );
  }
}

/// Ringkasan percobaan Trial Class yang dikirim ke server sampai endpoint trial ada (D3).
class TrialSummary {
  const TrialSummary({
    required this.lessonId,
    required this.tags,
    required this.rating,
  });
  final int lessonId;
  final List<String> tags;
  final int rating;

  Json toJson() => {'lesson_id': lessonId, 'tags': tags, 'rating': rating};
}
