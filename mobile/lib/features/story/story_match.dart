import 'dart:math' as math;

import '../../models/activity.dart';
import '../../models/directory.dart';
import '../../models/enums.dart';

/// Panjang cerita yang dipakai; sisanya diabaikan supaya pencarian tetap cepat.
const maxStoryLength = 400;

/// Satu bagian teks pada sebuah dokumen, dengan bobot seberapa penting untuk pencocokan.
class Field {
  const Field(this.label, this.text, this.weight);
  final String label;
  final String text;
  final double weight;
}

/// Sesuatu yang bisa dicocokkan dengan cerita: kegiatan atau unit di direktori.
class MatchDoc {
  const MatchDoc({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.fields,
    this.activity,
    this.org,
    this.level,
    this.kind,
    this.durationMin,
    this.cost,
    this.campuses = const {},
  });

  final String id;
  final String title;
  final String subtitle;
  final List<Field> fields;
  final Activity? activity;
  final DirectoryOrg? org;

  /// Fakta untuk petunjuk seperti "santai" atau "gratis". Null berarti tidak diketahui,
  /// dan tidak pernah dianggap cocok.
  final ActivityLevel? level;
  final ActivityKind? kind;
  final int? durationMin;
  final int? cost;
  final Set<Campus> campuses;
}

class StoryHit {
  const StoryHit(this.doc, this.score, this.reasons);
  final MatchDoc doc;
  final double score;

  /// Alasan yang semuanya bisa ditelusuri ke data; tidak ada yang dikarang.
  final List<String> reasons;
}

MatchDoc docFromActivity(
  Activity a, {
  Map<String, String> tagLabels = const {},
}) {
  final tags = [for (final t in a.tags) tagLabels[t] ?? t.replaceAll('-', ' ')];
  return MatchDoc(
    id: 'activity-${a.id}',
    title: a.title,
    subtitle: a.provider.name,
    activity: a,
    level: a.level,
    kind: a.kind,
    durationMin: a.durationMin,
    cost: a.cost,
    campuses: {for (final s in a.sessions) s.campus},
    fields: [
      Field('judul', a.title, 3),
      Field('topik', tags.join(' '), 3),
      Field('penyelenggara', a.provider.name, 2),
      Field('deskripsi', a.description, 1),
      Field('yang akan kamu alami', a.expectations, 1),
    ],
  );
}

MatchDoc docFromOrg(DirectoryOrg o) => MatchDoc(
  id: 'org-${o.id}',
  title: o.name,
  subtitle: [o.type, if (o.group.isNotEmpty) o.group].join(' · '),
  org: o,
  fields: [
    Field('nama', o.name, 3),
    Field('topik', o.topics.join(' '), 3),
    Field('bidang', o.group, 2),
    Field('jenis', o.type, 1),
    Field('ringkasan', o.summary, 1),
  ],
);

// ---------- Teks ----------

const _stopwords = {
  'yang',
  'dan',
  'di',
  'ke',
  'dari',
  'untuk',
  'dengan',
  'atau',
  'ini',
  'itu',
  'aku',
  'saya',
  'gue',
  'gw',
  'kamu',
  'ingin',
  'pengen',
  'mau',
  'pingin',
  'pengin',
  'cari',
  'mencari',
  'nyari',
  'bisa',
  'ada',
  'apa',
  'yg',
  'sih',
  'dong',
  'deh',
  'banget',
  'sekali',
  'lebih',
  'agar',
  'supaya',
  'karena',
  'jadi',
  'juga',
  'pun',
  'lah',
  'kah',
  'nya',
  'sebuah',
  'para',
  'akan',
  'sedang',
  'lagi',
  'masih',
  'udah',
  'sudah',
  'belum',
  'saja',
  'aja',
  'kok',
  'ya',
  'nih',
  'tuh',
  'pada',
  'dalam',
  'oleh',
  'kita',
  'kami',
  'mereka',
  'ikut',
  'gabung',
  'bergabung',
  'kegiatan',
  'acara',
  'unit',
  'organisasi',
  'ukm',
  'kampus',
  'itb',
  'coba',
  'mencoba',
  'belajar',
  'the',
  'and',
  'to',
  'a',
  'i',
  'want',
  'with',
  'tidak',
  'nggak',
  'ngga',
  'gak',
  'ga',
  'jangan',
  'bukan',
  'kurang',
  'tak',
  'ndak',
  'terlalu',
  'sangat',
  'agak',
  'cukup',
  'seperti',
  'semacam',
  'kayak',
  'macam',
  'dgn',
  'utk',
  'sama',
  'bareng',
  'biar',
  'satu',
  'dua',
  'tiga',
  'semua',
  'orang',
  'minat',
  'hal',
  'sesuatu',
  'banyak',
  'baru',
  'kali',
  'lain',
  'gitu',
  'gini',
  'soal',
  'tentang',
  'bidang',
};

const _negations = {
  'tidak',
  'nggak',
  'ngga',
  'gak',
  'ga',
  'jangan',
  'bukan',
  'kurang',
  'tak',
  'ndak',
};
const _calm = {
  'santai',
  'ringan',
  'rileks',
  'pemula',
  'newbie',
  'ringan-ringan',
  'chill',
  'fun',
};
const _intense = {
  'serius',
  'intens',
  'intensif',
  'kompetisi',
  'lomba',
  'juara',
  'kompetitif',
  'berat',
  'sibuk',
  'padat',
};
const _cheap = {'gratis', 'murah', 'hemat', 'free'};
const _campusWords = {
  'ganesha': Campus.ganesha,
  'jatinangor': Campus.jatinangor,
  'cirebon': Campus.cirebon,
};

/// Kelompok kata yang dianggap sama maksudnya. Kunci hanya pengenal kelompok.
const _concepts = <String, List<String>>{
  'robot': [
    'robot',
    'robotika',
    'drone',
    'uav',
    'pesawat',
    'mekatronika',
    'otomasi',
    'elektronika',
    'iot',
    'arduino',
  ],
  'teknologi': [
    'teknologi',
    'coding',
    'ngoding',
    'program',
    'programming',
    'pemrograman',
    'software',
    'aplikasi',
    'developer',
    'komputer',
    'web',
    'cloud',
    'tech',
    'informatika',
  ],
  'ai': [
    'ai',
    'kecerdasan',
    'buatan',
    'machine',
    'learning',
    'data',
    'sains-data',
    'analitik',
  ],
  'desain': [
    'desain',
    'design',
    'ui',
    'ux',
    'gambar',
    'ilustrasi',
    'grafis',
    'visual',
    'kreatif',
    'antarmuka',
  ],
  'musik': [
    'musik',
    'nyanyi',
    'menyanyi',
    'vokal',
    'paduan',
    'suara',
    'angklung',
    'gamelan',
    'karawitan',
    'band',
    'gitar',
    'orkestra',
    'lagu',
  ],
  'seni': [
    'seni',
    'budaya',
    'teater',
    'akting',
    'drama',
    'tari',
    'menari',
    'panggung',
    'pertunjukan',
  ],
  'media': [
    'film',
    'video',
    'fotografi',
    'foto',
    'sinema',
    'sinematografi',
    'editing',
    'konten',
    'media',
    'jurnalistik',
    'menulis',
  ],
  'olahraga': [
    'olahraga',
    'sport',
    'basket',
    'voli',
    'futsal',
    'renang',
    'panahan',
    'taekwondo',
    'bulutangkis',
    'badminton',
    'lari',
    'sepak',
    'bola',
    'kebugaran',
    'fitness',
    'atletik',
  ],
  'catur': ['catur', 'strategi', 'permainan', 'board', 'game'],
  'bisnis': [
    'bisnis',
    'startup',
    'wirausaha',
    'kewirausahaan',
    'usaha',
    'entrepreneur',
    'jualan',
    'dagang',
    'koperasi',
    'ide',
  ],
  'sosial': [
    'sosial',
    'relawan',
    'volunteer',
    'kemanusiaan',
    'donor',
    'darurat',
    'bencana',
    'pertolongan',
    'pmi',
    'pengabdian',
    'masyarakat',
  ],
  'sains': [
    'sains',
    'astronomi',
    'bintang',
    'langit',
    'teleskop',
    'fisika',
    'kimia',
    'biologi',
    'matematika',
    'riset',
    'penelitian',
    'ilmiah',
  ],
  'alam': [
    'alam',
    'gunung',
    'mendaki',
    'hiking',
    'lingkungan',
    'camping',
    'pecinta',
  ],
  'bahasa': [
    'bahasa',
    'debat',
    'pidato',
    'english',
    'inggris',
    'mun',
    'public',
    'speaking',
  ],
  'agama': [
    'agama',
    'islam',
    'kristen',
    'katolik',
    'hindu',
    'buddha',
    'rohani',
    'kajian',
    'ibadah',
  ],
  'teman': [
    'teman',
    'kenalan',
    'komunitas',
    'pertemanan',
    'sosialisasi',
    'networking',
    'relasi',
    'circle',
    'friends',
  ],
  'kepemimpinan': [
    'kepemimpinan',
    'leadership',
    'organisasi',
    'kaderisasi',
    'pemimpin',
    'manajemen',
  ],
};

final Map<String, String> _conceptOf = {
  for (final e in _concepts.entries)
    for (final w in e.value) w: e.key,
};

String _strip(String word) {
  for (final suffix in const ['nya', 'lah', 'kah']) {
    if (word.length > suffix.length + 3 && word.endsWith(suffix)) {
      return word.substring(0, word.length - suffix.length);
    }
  }
  return word;
}

/// Kata-kata bermakna dari [text]: huruf kecil, tanpa tanda baca dan kata sambung.
List<String> tokenize(String text) {
  final cleaned = text.toLowerCase().replaceAll(
    RegExp(r'[^\p{L}\p{N}\s-]', unicode: true),
    ' ',
  );
  return [
    for (final raw in cleaned.split(RegExp(r'[\s]+')))
      if (raw.replaceAll('-', '').isNotEmpty)
        for (final word in [_strip(raw.replaceAll(RegExp(r'^-+|-+$'), ''))])
          if (word.isNotEmpty &&
              (word.length > 1 || word == 'a') &&
              !_stopwords.contains(word))
            word,
  ];
}

String? _conceptFor(String token) {
  final direct = _conceptOf[token];
  if (direct != null) return direct;
  // Reduplikasi dan imbuhan ringan: "robot-robot", "berdesain".
  if (token.contains('-')) return _conceptOf[token.split('-').first];
  return null;
}

class _Match {
  _Match(this.word, this.fieldLabel, this.found);
  final String word;
  final String fieldLabel;
  final String found;
}

/// Mencocokkan [story] dengan [docs]. Hanya dokumen yang benar-benar menyebut sesuatu dari cerita
/// (kata yang sama atau kelompok kata yang sama) yang muncul; petunjuk seperti "santai" atau
/// "gratis" hanya mengurutkan ulang, kecuali cerita tidak menyebut topik sama sekali.
List<StoryHit> matchStory(String story, List<MatchDoc> docs, {int limit = 8}) {
  final text = story.length > maxStoryLength
      ? story.substring(0, maxStoryLength)
      : story;
  final tokens = tokenize(text);
  if (tokens.isEmpty || docs.isEmpty) return const [];

  // Petunjuk gaya: "jangan yang terlalu sibuk" berarti santai, bukan intens. Negasi dicari di
  // kata-kata asli (kata sambung belum dibuang) dalam beberapa kata sebelum kata petunjuk.
  final raw = text
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}\s-]', unicode: true), ' ')
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .map(_strip)
      .toList();
  bool negated(int at) {
    for (var k = math.max(0, at - 4); k < at; k++) {
      if (_negations.contains(raw[k])) return true;
    }
    return false;
  }

  var calm = false, intense = false, cheap = false;
  final campuses = <Campus>{};
  for (var i = 0; i < raw.length; i++) {
    final t = raw[i];
    if (_calm.contains(t)) calm = true;
    if (_intense.contains(t)) {
      if (negated(i)) {
        calm = true;
      } else {
        intense = true;
      }
    }
    if (_cheap.contains(t)) cheap = true;
    final campus = _campusWords[t];
    if (campus != null) campuses.add(campus);
  }
  if (calm && intense) intense = false;

  // Kata cerita yang punya makna topik: kata itu sendiri atau kelompoknya.
  final cues = {..._calm, ..._intense, ..._cheap, ..._campusWords.keys};
  final queryWords = <String, String?>{}; // kata -> kelompok (boleh kosong)
  for (final t in tokens) {
    if (cues.contains(t)) continue;
    queryWords.putIfAbsent(t, () => _conceptFor(t));
  }

  // Seberapa langka sebuah kata di antara dokumen: kata langka lebih menentukan.
  final docTokens = [
    for (final d in docs) [for (final f in d.fields) tokenize(f.text)],
  ];
  double rarity(String word, String? concept) {
    var df = 0;
    for (final perField in docTokens) {
      final found = perField.any(
        (ts) => ts.any(
          (t) => t == word || (concept != null && _conceptFor(t) == concept),
        ),
      );
      if (found) df++;
    }
    return math.log(1 + docs.length / (1 + df));
  }

  final weights = {
    for (final e in queryWords.entries) e.key: rarity(e.key, e.value),
  };

  final hits = <StoryHit>[];
  for (var i = 0; i < docs.length; i++) {
    final doc = docs[i];
    var score = 0.0;
    final matches = <_Match>[];
    for (final e in queryWords.entries) {
      _Match? best;
      var bestWeight = 0.0;
      for (var f = 0; f < doc.fields.length; f++) {
        final field = doc.fields[f];
        for (final t in docTokens[i][f]) {
          final exact = t == e.key;
          final sameConcept =
              !exact && e.value != null && _conceptFor(t) == e.value;
          if (!exact && !sameConcept) continue;
          // Kata yang persis sama diberi bonus, supaya mengalahkan kecocokan lewat kelompok makna
          // walau muncul di bagian yang kurang penting.
          final w = exact ? field.weight + 1.5 : field.weight * 0.6;
          if (w > bestWeight) {
            bestWeight = w;
            best = _Match(e.key, field.label, t);
          }
        }
      }
      if (best != null) {
        score += bestWeight * (weights[e.key] ?? 1);
        matches.add(best);
      }
    }

    final facts = <String>[];
    var bonus = 0.0;
    if (calm) {
      if (doc.level == ActivityLevel.beginner ||
          doc.level == ActivityLevel.all) {
        bonus += 0.8;
        facts.add(
          doc.level == ActivityLevel.beginner ? 'level pemula' : 'semua level',
        );
      }
      if (doc.kind == ActivityKind.meetup) {
        bonus += 0.8;
        facts.add('kumpul rutin yang santai');
      }
      if (doc.durationMin != null && doc.durationMin! <= 60) {
        bonus += 0.4;
        facts.add('${doc.durationMin} menit saja');
      }
    }
    if (intense) {
      if (doc.level == ActivityLevel.intermediate) {
        bonus += 0.8;
        facts.add('level menengah');
      }
      if (doc.kind == ActivityKind.sprint) {
        bonus += 0.4;
        facts.add('sprint dengan hasil nyata');
      }
    }
    if (cheap && doc.cost == 0) {
      bonus += 0.5;
      facts.add('gratis');
    }
    final campusHit = campuses.intersection(doc.campuses);
    if (campusHit.isNotEmpty) {
      bonus += 0.6;
      facts.add(
        'ada sesi di ${campusHit.map((c) => c.name[0].toUpperCase() + c.name.substring(1)).join(' dan ')}',
      );
    }

    final onTopic = matches.isNotEmpty;
    if (queryWords.isNotEmpty && !onTopic) continue;
    if (!onTopic && bonus == 0) continue;
    final reasons = <String>[
      if (onTopic) 'Cocok dengan ceritamu soal ${_describe(matches.take(3))}.',
      if (facts.isNotEmpty) 'Cocok dengan ${_join(facts.take(3).toList())}.',
    ];
    hits.add(StoryHit(doc, score + bonus, reasons));
  }
  hits.sort((a, b) {
    final c = b.score.compareTo(a.score);
    return c != 0 ? c : a.doc.title.compareTo(b.doc.title);
  });
  return hits.take(limit).toList();
}

String _join(List<String> items) {
  if (items.length <= 1) return items.join();
  return '${items.sublist(0, items.length - 1).join(', ')} dan ${items.last}';
}

/// "“drone” ≈ “robotika” (judul); “robot” (topik)": kata dari ceritamu, kata di data yang
/// cocok bila berbeda, dan di bagian mana.
String _describe(Iterable<_Match> matches) => [
  for (final m in matches)
    m.word == m.found
        ? '“${m.word}” (${m.fieldLabel})'
        : '“${m.word}” ≈ “${m.found}” (${m.fieldLabel})',
].join('; ');
