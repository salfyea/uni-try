import 'json.dart';

/// Mini-kelas 5 sampai 10 menit untuk mencoba sebelum memesan sesi sungguhan.
class TrialLesson {
  const TrialLesson({
    required this.id,
    required this.slug,
    required this.title,
    required this.tags,
    required this.estMinutes,
    required this.steps,
    this.providerName,
    this.linkedActivityId,
  });

  final int id;
  final String slug;
  final String title;
  final List<String> tags;
  final int estMinutes;
  final List<TrialStep> steps;

  /// Null berarti dibuat tim UniTRY.
  final String? providerName;

  /// Kegiatan offline yang dituju tombol "Pesan sesi offline".
  final int? linkedActivityId;

  factory TrialLesson.fromJson(Json j) => TrialLesson(
    id: j['id'] as int,
    slug: j['slug'] as String,
    title: j['title'] as String,
    tags: stringList(j['tags']),
    estMinutes: j['est_minutes'] as int,
    providerName: (j['provider'] as Json?)?['name'] as String?,
    linkedActivityId: j['linked_activity_id'] as int?,
    steps: [for (final s in j['steps'] as List) TrialStep.fromJson(s as Json)],
  );
}

class StepOption {
  const StepOption({
    required this.id,
    required this.label,
    this.mock,
    this.signal,
  });
  final String id;
  final String label;

  /// Nama gambar layar yang digambar dari kode (kelas UI/UX).
  final String? mock;

  /// Sinyal gaya untuk Persona; hanya di langkah skenario.
  final String? signal;

  factory StepOption.fromJson(Json j) => StepOption(
    id: j['id'] as String,
    label: j['label'] as String,
    mock: j['mock'] as String?,
    signal: j['signal'] as String?,
  );
}

List<StepOption> _options(Object? raw) => [
  for (final o in raw as List) StepOption.fromJson(o as Json),
];

sealed class TrialStep {
  const TrialStep();

  factory TrialStep.fromJson(Json j) => switch (j['type']) {
    'info' => InfoStep(j['text'] as String),
    'choice' => ChoiceStep(
      prompt: j['prompt'] as String,
      options: _options(j['options']),
      answer: j['answer'] as String?,
      explain: j['explain'] as String,
    ),
    'scenario' => ScenarioStep(
      text: j['text'] as String,
      options: _options(j['options']),
    ),
    'blocks' => BlocksStep(
      grid: stringList(j['grid']),
      allowed: stringList(j['allowed']),
      maxBlocks: j['max_blocks'] as int,
      solution: stringList(j['solution']),
    ),
    'fix_code' => FixCodeStep(
      prompt: j['prompt'] as String,
      lines: stringList(j['lines']),
      bugLine: j['bug_line'] as int,
      explain: j['explain'] as String,
    ),
    'predict' => PredictStep(
      prompt: j['prompt'] as String,
      code: stringList(j['code']),
      options: stringList(j['options']),
      answer: j['answer'] as int,
      explain: j['explain'] as String,
    ),
    'reflect' => ReflectStep(j['prompt'] as String),
    final t => throw FormatException('Jenis langkah tidak dikenal: $t'),
  };
}

class InfoStep extends TrialStep {
  const InfoStep(this.text);
  final String text;
}

/// Tanpa jawaban salah; [answer] hanya untuk "banyak orang memilih ini".
class ChoiceStep extends TrialStep {
  const ChoiceStep({
    required this.prompt,
    required this.options,
    required this.explain,
    this.answer,
  });
  final String prompt;
  final List<StepOption> options;
  final String? answer;
  final String explain;
}

class ScenarioStep extends TrialStep {
  const ScenarioStep({required this.text, required this.options});
  final String text;
  final List<StepOption> options;
}

/// Tri Code: susun blok agar Tri sampai bendera. [solution] dipakai tes isi kelas.
class BlocksStep extends TrialStep {
  const BlocksStep({
    required this.grid,
    required this.allowed,
    required this.maxBlocks,
    required this.solution,
  });
  final List<String> grid;
  final List<String> allowed;
  final int maxBlocks;
  final List<String> solution;
}

class FixCodeStep extends TrialStep {
  const FixCodeStep({
    required this.prompt,
    required this.lines,
    required this.bugLine,
    required this.explain,
  });
  final String prompt;
  final List<String> lines;
  final int bugLine;
  final String explain;
}

class PredictStep extends TrialStep {
  const PredictStep({
    required this.prompt,
    required this.code,
    required this.options,
    required this.answer,
    required this.explain,
  });
  final String prompt;
  final List<String> code;
  final List<String> options;
  final int answer;
  final String explain;
}

class ReflectStep extends TrialStep {
  const ReflectStep(this.prompt);
  final String prompt;
}

class TrialAttempt {
  const TrialAttempt({
    required this.lessonId,
    required this.finishedAt,
    required this.rating,
    required this.signals,
    this.note = '',
  });

  final int lessonId;
  final DateTime finishedAt;

  /// Seberapa seru, 1 sampai 5. Bukan nilai lulus.
  final int rating;
  final List<String> signals;
  final String note;

  factory TrialAttempt.fromJson(Json j) => TrialAttempt(
    lessonId: j['lesson_id'] as int,
    finishedAt: parseTime(j['finished_at']),
    rating: j['rating'] as int,
    signals: stringList(j['signals']),
    note: j['note'] as String? ?? '',
  );

  Json toJson() => {
    'lesson_id': lessonId,
    'finished_at': finishedAt.toUtc().toIso8601String(),
    'rating': rating,
    'signals': signals,
    'note': note,
  };
}
