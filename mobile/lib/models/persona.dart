import 'json.dart';
import 'trial_lesson.dart';

enum PersonaDepth { quick, deep }

class PersonaScenario {
  const PersonaScenario({
    required this.id,
    required this.depth,
    required this.text,
    required this.options,
  });
  final String id;
  final PersonaDepth depth;
  final String text;

  /// Setiap pilihan membawa satu sinyal gaya (terstruktur, eksperimen, dst.).
  final List<StepOption> options;

  factory PersonaScenario.fromJson(Json j) => PersonaScenario(
    id: j['id'] as String,
    depth: j['depth'] == 'deep' ? PersonaDepth.deep : PersonaDepth.quick,
    text: j['text'] as String,
    options: [
      for (final o in j['options'] as List) StepOption.fromJson(o as Json),
    ],
  );
}

class PersonaQuestions {
  const PersonaQuestions({
    required this.version,
    required this.scenarios,
    required this.open,
  });
  final String version;
  final List<PersonaScenario> scenarios;

  /// Pertanyaan terbuka versi dalam: (id, prompt).
  final List<(String, String)> open;

  List<PersonaScenario> of(PersonaDepth depth) =>
      scenarios.where((s) => s.depth == depth).toList();

  factory PersonaQuestions.fromJson(Json j) => PersonaQuestions(
    version: j['version'] as String,
    scenarios: [
      for (final s in j['scenarios'] as List)
        PersonaScenario.fromJson(s as Json),
    ],
    open: [
      for (final o in j['open'] as List)
        ((o as Json)['id'] as String, o['prompt'] as String),
    ],
  );
}

class PersonaMatch {
  const PersonaMatch({
    required this.kind,
    required this.ref,
    required this.reason,
    this.name,
  });

  /// `unit` = id katalog ITB, `activity` = id kegiatan.
  final String kind;
  final String ref;
  final String reason;

  /// Nama unit atau kegiatan dari data server, bukan tulisan AI.
  final String? name;
}

/// Bahan refleksi, bukan diagnosis psikologis.
class Persona {
  const Persona({
    required this.name,
    required this.summary,
    required this.strengths,
    required this.watchOuts,
    required this.environments,
    required this.roles,
    required this.suggestedTags,
    required this.matches,
    required this.isFallback,
  });

  final String name;
  final String summary;
  final List<String> strengths;
  final List<String> watchOuts;
  final List<String> environments;
  final List<(String label, String why)> roles;
  final List<String> suggestedTags;
  final List<PersonaMatch> matches;

  /// True bila dihasilkan aturan, bukan AI; app mengatakannya terus terang.
  final bool isFallback;

  factory Persona.fromJson(Json j) => Persona(
    name: j['name'] as String,
    summary: j['summary'] as String,
    strengths: stringList(j['strengths']),
    watchOuts: stringList(j['watch_outs']),
    environments: stringList(j['environments']),
    roles: [
      for (final r in j['roles'] as List)
        ((r as Json)['label'] as String, r['why'] as String),
    ],
    suggestedTags: stringList(j['suggested_tags']),
    matches: [
      for (final m in j['matches'] as List? ?? const [])
        PersonaMatch(
          kind: (m as Json)['kind'] as String,
          ref: m['ref'] as String,
          reason: m['reason'] as String,
          name: m['name'] as String?,
        ),
    ],
    isFallback: j['source'] != 'ai',
  );
}
