import 'json.dart';

bool _isHttps(String value) {
  final uri = Uri.tryParse(value);
  return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
}

/// Hanya tautan https yang dipakai; data dari luar tidak dipercaya begitu saja.
List<String> httpsLinks(Object? raw) => [
  for (final v in (raw as List? ?? const []))
    if (v is String && _isHttps(v)) v,
];

String _text(Object? raw) => raw is String ? raw : '';

List<String> _strings(Object? raw) => [
  for (final v in (raw as List? ?? const []))
    if (v is String) v,
];

String _searchable(Json j) => [
  for (final key in const [
    'name',
    'summary',
    'type',
    'group',
    'organizer',
    'category',
  ])
    _text(j[key]),
  ..._strings(j['aliases']),
  ..._strings(j['topics']),
  ..._strings(j['campuses']),
  ..._strings(j['prodi']),
].join(' ').toLowerCase();

/// UKM, HMPS, komunitas, atau lembaga lain di ITB.
class DirectoryOrg {
  const DirectoryOrg({
    required this.id,
    required this.name,
    required this.type,
    required this.group,
    required this.summary,
    required this.topics,
    required this.guideId,
    required this.instagram,
    required this.sources,
    required this.searchText,
  });

  final String id;
  final String name;
  final String type;
  final String group;
  final String summary;
  final List<String> topics;
  final String guideId;
  final String? instagram;
  final List<String> sources;

  /// Gabungan kolom yang bisa dicari, huruf kecil; dipakai pencarian di mode contoh.
  final String searchText;

  factory DirectoryOrg.fromJson(Json j) {
    final ig = _text(j['ig']);
    return DirectoryOrg(
      id: j['id'] as String,
      name: j['name'] as String,
      type: _text(j['type']),
      group: _text(j['group']),
      summary: _text(j['summary']),
      topics: _strings(j['topics']),
      guideId: _text(j['guide_id']),
      instagram: _isHttps(ig) ? ig : null,
      sources: httpsLinks(j['sources']),
      searchText: _searchable(j),
    );
  }
}

/// Kepanitiaan tahunan, misalnya AMI atau TPKK.
class DirectoryCommittee {
  const DirectoryCommittee({
    required this.id,
    required this.name,
    required this.organizer,
    required this.category,
    required this.summary,
    required this.status,
    required this.window,
    required this.guideId,
    required this.sources,
    required this.searchText,
  });

  final String id;
  final String name;
  final String organizer;
  final String category;
  final String summary;

  /// `belum_terverifikasi` atau `ditutup`.
  final String status;
  final String window;
  final String guideId;
  final List<String> sources;
  final String searchText;

  bool get isClosed => status == 'ditutup';

  factory DirectoryCommittee.fromJson(Json j) => DirectoryCommittee(
    id: j['id'] as String,
    name: j['name'] as String,
    organizer: _text(j['organizer']),
    category: _text(j['category']),
    summary: _text(j['summary']),
    status: _text(j['recruitment_status']),
    window: _text(j['typical_window']),
    guideId: _text(j['guide_id']),
    sources: httpsLinks(j['sources']),
    searchText: _searchable(j),
  );
}

/// Langkah umum untuk bergabung, dipakai bersama oleh banyak unit.
class DirectoryGuide {
  const DirectoryGuide({
    required this.title,
    required this.eligibility,
    required this.flow,
    required this.steps,
    required this.sources,
  });

  final String title;
  final String? eligibility;
  final List<String> flow;
  final List<String> steps;
  final List<String> sources;

  factory DirectoryGuide.fromJson(Json j) => DirectoryGuide(
    title: _text(j['title']),
    eligibility: j['eligibility'] is String ? j['eligibility'] as String : null,
    flow: _strings(j['typical_flow']),
    steps: _strings(j['steps']),
    sources: httpsLinks(j['sources']),
  );
}

class Directory {
  const Directory({
    required this.orgs,
    required this.committees,
    required this.guides,
  });

  final List<DirectoryOrg> orgs;
  final List<DirectoryCommittee> committees;
  final Map<String, DirectoryGuide> guides;

  factory Directory.fromJson(Json j) => Directory(
    orgs: [
      for (final o in j['organizations'] as List? ?? const [])
        DirectoryOrg.fromJson(o as Json),
    ],
    committees: [
      for (final c in j['committees'] as List? ?? const [])
        DirectoryCommittee.fromJson(c as Json),
    ],
    guides: {
      for (final e in (j['onboarding_guides'] as Map? ?? const {}).entries)
        e.key as String: DirectoryGuide.fromJson(e.value as Json),
    },
  );
}
