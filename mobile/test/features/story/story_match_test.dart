import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/features/story/story_match.dart';
import 'package:unitry/models/activity.dart';
import 'package:unitry/models/directory.dart';
import 'package:unitry/models/enums.dart';

import '../../support/fixtures.dart';

DirectoryOrg org(
  String id,
  String name,
  String summary, {
  String type = 'UKM',
  String group = 'Umum',
  List<String> topics = const [],
}) => DirectoryOrg.fromJson({
  'id': id,
  'name': name,
  'type': type,
  'group': group,
  'summary': summary,
  'topics': topics,
  'guide_id': 'panduan-ukm',
});

final orgs = [
  org(
    'a',
    'Aksantara',
    'Tim riset pesawat tanpa awak (UAV/drone) untuk kompetisi nasional.',
    group: 'Pendidikan',
  ),
  org(
    'b',
    'Unit Robotika (URO)',
    'Unit riset dan kompetisi bidang robotika.',
    group: 'Pendidikan',
  ),
  org(
    'c',
    'Keluarga Paduan Angklung',
    'Unit seni budaya dengan fokus pada angklung.',
    group: 'Seni budaya',
  ),
  org(
    'd',
    'Persatuan Catur Mahasiswa',
    'Unit dengan fokus pada catur.',
    group: 'Olahraga',
  ),
  org(
    'e',
    'Techno Entrepreneur Club',
    'Kewirausahaan berbasis teknologi dan startup.',
    group: 'Pendidikan',
  ),
];

List<MatchDoc> activityDocs() => [
  for (final j in fixture('activities') as List)
    docFromActivity(Activity.fromJson(j as Map<String, dynamic>)),
];

List<MatchDoc> orgDocs() => [for (final o in orgs) docFromOrg(o)];

String titleOf(StoryHit h) => h.doc.title;

void main() {
  group('tokenize', () {
    test('huruf kecil, tanpa tanda baca, tanpa kata sambung', () {
      expect(tokenize('Aku PENGEN coba Drone, dan cari teman!'), [
        'drone',
        'teman',
      ]);
      expect(tokenize('robot-robot'), ['robot-robot']);
      expect(tokenize('temannya'), ['teman']);
    });

    test('kosong, hanya kata sambung, hanya tanda baca, dan emoji tidak menghasilkan apa-apa', () {
      for (final text in [
        '',
        '   ',
        'aku mau yang dan di',
        '!!! ??? ...',
        '😀😀',
        '\n\t',
      ]) {
        expect(tokenize(text), isEmpty, reason: text);
      }
    });
  });

  group('pencocokan topik', () {
    test('kata yang sama menang, kelompok kata yang sama menyusul', () {
      final hits = matchStory('pengen coba drone', orgDocs());
      expect(hits.map(titleOf).take(2), ['Aksantara', 'Unit Robotika (URO)']);
      expect(hits.first.reasons.first, contains('“drone”'));
      expect(hits.first.reasons.first, contains('ringkasan'));
      // Unit yang tidak ada hubungannya tidak ikut.
      expect(hits.map(titleOf), isNot(contains('Keluarga Paduan Angklung')));
    });

    test(
      'sinonim: "nyanyi" menemukan paduan angklung lewat kelompok musik',
      () {
        final hits = matchStory('suka nyanyi bareng', orgDocs());
        expect(hits.single.doc.title, 'Keluarga Paduan Angklung');
      },
    );

    test('kata langka lebih menentukan daripada kata umum', () {
      final docs = [
        docFromOrg(
          org('x', 'Klub X', 'komunitas teknologi', topics: ['teknologi']),
        ),
        docFromOrg(
          org(
            'y',
            'Klub Y',
            'komunitas teknologi dan astronomi',
            topics: ['teknologi', 'astronomi'],
          ),
        ),
        docFromOrg(
          org('z', 'Klub Z', 'komunitas teknologi', topics: ['teknologi']),
        ),
      ];
      expect(
        matchStory('teknologi dan astronomi', docs).first.doc.title,
        'Klub Y',
      );
    });

    test('tidak ada yang cocok berarti daftar kosong, bukan tebakan', () {
      expect(matchStory('zzzz qqqq', orgDocs()), isEmpty);
      expect(matchStory('', orgDocs()), isEmpty);
      expect(matchStory('drone', const []), isEmpty);
    });

    test('batas jumlah hasil dipatuhi dan urutannya stabil', () {
      final docs = [
        for (var i = 0; i < 20; i++)
          docFromOrg(org('o$i', 'Unit $i', 'robotika dasar')),
      ];
      final a = matchStory('robotika', docs, limit: 5);
      expect(a, hasLength(5));
      expect(
        matchStory('robotika', docs, limit: 5).map(titleOf),
        a.map(titleOf),
      );
    });
  });

  group('petunjuk gaya', () {
    test('"santai" mengutamakan pemula, kumpul rutin, dan durasi singkat', () {
      final hits = matchStory('cari yang santai aja', activityDocs());
      expect(hits.first.doc.title, 'Lari Sore Saraga');
      expect(hits.first.reasons.join(' '), contains('kumpul rutin'));
    });

    test('"tidak terlalu sibuk" berarti santai, bukan serius', () {
      final calm = matchStory(
        'desain tapi tidak terlalu sibuk',
        activityDocs(),
      );
      final intense = matchStory('desain tapi serius', activityDocs());
      expect(calm.first.reasons.join(' '), isNot(contains('menengah')));
      expect(calm.first.doc.title, intense.first.doc.title);
      // Negasi membalik maknanya: "jangan intens" tidak mengejar sprint.
      final negated = matchStory('robot jangan intens', activityDocs());
      expect(
        negated.first.reasons.join(' '),
        isNot(contains('sprint dengan hasil nyata')),
      );
    });

    test('"gratis" hanya mengurutkan ulang dan hanya menyebut gratis bila biayanya nol', () {
      final docs = [
        MatchDoc(
          id: '1',
          title: 'Berbayar',
          subtitle: '',
          cost: 50000,
          fields: const [Field('judul', 'workshop desain', 3)],
        ),
        MatchDoc(
          id: '2',
          title: 'Gratis',
          subtitle: '',
          cost: 0,
          fields: const [Field('judul', 'workshop desain', 3)],
        ),
      ];
      final hits = matchStory('workshop desain gratis', docs);
      expect(hits.first.doc.title, 'Gratis');
      expect(hits.first.reasons.join(' '), contains('gratis'));
      expect(hits.last.reasons.join(' '), isNot(contains('gratis')));
    });

    test('kampus yang disebut hanya cocok dengan sesi di kampus itu', () {
      final docs = [
        MatchDoc(
          id: '1',
          title: 'Di Ganesha',
          subtitle: '',
          campuses: {Campus.ganesha},
          fields: const [Field('judul', 'latihan basket', 3)],
        ),
        MatchDoc(
          id: '2',
          title: 'Di Cirebon',
          subtitle: '',
          campuses: {Campus.cirebon},
          fields: const [Field('judul', 'latihan basket', 3)],
        ),
      ];
      final hits = matchStory('basket di Cirebon', docs);
      expect(hits.first.doc.title, 'Di Cirebon');
      expect(hits.first.reasons.join(' '), contains('Cirebon'));
    });

    test('fakta yang tidak diketahui tidak pernah dianggap cocok', () {
      final unknown = MatchDoc(
        id: '1',
        title: 'Tanpa data',
        subtitle: '',
        fields: const [Field('judul', 'musik', 3)],
      );
      final hits = matchStory('musik yang santai dan gratis', [unknown]);
      expect(hits.single.reasons.join(' '), isNot(contains('pemula')));
      expect(hits.single.reasons.join(' '), isNot(contains('gratis')));
      expect(hits.single.reasons.join(' '), isNot(contains('kumpul rutin')));
    });
  });

  group('alasan', () {
    test('semua kata dari ceritamu yang dikutip benar-benar ada di cerita', () {
      const story = 'Pengen coba drone dan robot, cari teman, yang santai ya';
      final quote = RegExp('“([^”]+)”(?: ≈ “([^”]+)”)?');
      for (final hit in matchStory(story, [...orgDocs(), ...activityDocs()])) {
        for (final m in quote.allMatches(hit.reasons.join(' '))) {
          // Kata pertama selalu dari ceritamu; yang setelah "≈" dari data.
          expect(
            story.toLowerCase(),
            contains(m.group(1)!),
            reason: hit.doc.title,
          );
        }
        expect(hit.reasons, isNotEmpty, reason: hit.doc.title);
      }
    });

    test('"jangan yang terlalu sibuk" dibaca santai walau negasinya agak jauh', () {
      const story =
          'Pengen coba drone dan robot, cari teman satu minat, tapi jangan yang terlalu sibuk';
      final hits = matchStory(story, [...activityDocs(), ...orgDocs()]);
      expect(hits.first.doc.title, 'Gerakkan Robot Pertamamu');
      for (final h in hits) {
        expect(
          h.reasons.join(' '),
          isNot(contains('sprint dengan hasil nyata')),
          reason: h.doc.title,
        );
        expect(
          h.reasons.join(' '),
          isNot(contains('level menengah')),
          reason: h.doc.title,
        );
      }
      expect(hits.first.reasons.join(' '), contains('level pemula'));
    });

    test('kata bilangan dan pengisi seperti "satu" tidak dianggap topik', () {
      final docs = [
        MatchDoc(
          id: '1',
          title: 'Redesain Satu Layar',
          subtitle: '',
          fields: const [Field('judul', 'Redesain Satu Layar Aplikasi', 3)],
        ),
      ];
      expect(matchStory('satu minat saja', docs), isEmpty);
    });

    test('hanya fakta yang benar yang disebut', () {
      final docs = activityDocs();
      for (final hit in matchStory('robot yang santai dan gratis', docs)) {
        final text = hit.reasons.join(' ');
        final a = hit.doc.activity!;
        if (text.contains('level pemula')) {
          expect(a.level, ActivityLevel.beginner);
        }
        if (text.contains('gratis')) {
          expect(a.cost, 0);
        }
        if (text.contains('menit saja')) {
          expect(a.durationMin, lessThanOrEqualTo(60));
        }
        if (text.contains('kumpul rutin')) {
          expect(a.kind, ActivityKind.meetup);
        }
      }
    });
  });

  group('input ekstrem', () {
    test('cerita sangat panjang dipotong dan tetap cepat', () {
      final long = 'drone ' * 20000;
      final sw = Stopwatch()..start();
      final hits = matchStory(long, orgDocs());
      expect(sw.elapsedMilliseconds, lessThan(2000));
      expect(hits.first.doc.title, 'Aksantara');
    });

    test(
      'karakter aneh, HTML, dan huruf Unicode tidak menimbulkan kesalahan',
      () {
        for (final text in [
          '<script>alert(1)</script> drone',
          'dröne ünïcode 日本語 drone',
          'drone\u0000​',
          r'$(rm -rf) drone ../../',
        ]) {
          final hits = matchStory(text, orgDocs());
          expect(hits.isNotEmpty, isTrue, reason: text);
        }
      },
    );
  });
}
