import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/features/interest_map/map_graph.dart';
import 'package:unitry/models/enums.dart';
import 'package:unitry/models/profile.dart';
import 'package:unitry/models/recommendation.dart';
import 'package:unitry/models/tag.dart';

import '../../support/fixtures.dart';

Profile profile({
  List<String> interests = const ['robotika', 'desain'],
  List<String> goals = const ['cari-teman'],
}) => Profile(
  interests: interests,
  goals: goals,
  experienceLevel: ExperienceLevel.beginner,
  campus: Campus.ganesha,
  maxDurationMin: 90,
  formatPrefs: const [],
  slots: const [],
);

List<Tag> tags() => [
  for (final t in fixture('tags') as List)
    Tag.fromJson(t as Map<String, dynamic>),
];

/// Rekomendasi contoh, diperbanyak dengan id baru supaya bisa menguji batas jumlah.
List<Recommendation> recs([int count = 2]) {
  final base = fixture('recommendations') as List;
  return [
    for (var i = 0; i < count; i++)
      Recommendation.fromJson(
        _withIds(
          base[i % base.length] as Map<String, dynamic>,
          i + 1000,
          score: 0.9 - i * 0.01,
          original: i < base.length,
        ),
      ),
  ];
}

Map<String, dynamic> _withIds(
  Map<String, dynamic> json,
  int id, {
  required double score,
  required bool original,
}) {
  if (original) return {...json, 'score': score};
  final activity = {...(json['activity'] as Map<String, dynamic>), 'id': id};
  final session = {
    ...(json['session'] as Map<String, dynamic>),
    'id': id,
    'activity_id': id,
  };
  return {...json, 'activity': activity, 'session': session, 'score': score};
}

void main() {
  group('susunan peta', () {
    test('tanpa profil petanya kosong', () {
      expect(
        buildMapGraph(profile: null, tags: tags(), recs: recs()).nodes,
        isEmpty,
      );
    });

    test('profil tanpa rekomendasi hanya berisi kamu, minat, dan tujuan', () {
      final g = buildMapGraph(profile: profile(), tags: tags(), recs: const []);
      expect(g.ofKind(MapKind.me), hasLength(1));
      expect(g.ofKind(MapKind.interest), hasLength(2));
      expect(g.ofKind(MapKind.goal), hasLength(1));
      expect(g.ofKind(MapKind.activity), isEmpty);
      expect(g.edges, hasLength(3));
    });

    test(
      'label memakai nama tag, dan slug yang tidak dikenal tetap terbaca',
      () {
        final g = buildMapGraph(
          profile: profile(interests: const ['robotika', 'sains-bumi']),
          tags: tags(),
          recs: const [],
        );
        expect(g.node('interest-robotika')!.label, 'Robotika');
        expect(g.node('interest-sains-bumi')!.label, 'sains bumi');
      },
    );

    test('kegiatan terhubung ke minat yang sama, lalu ke sesinya', () {
      final g = buildMapGraph(profile: profile(), tags: tags(), recs: recs());
      final robot = g
          .ofKind(MapKind.activity)
          .firstWhere((n) => n.label.contains('Robot'));
      expect(
        g.edges.any((e) => e.from == 'interest-robotika' && e.to == robot.id),
        isTrue,
      );
      expect(
        g.edges.any((e) => e.from == robot.id && e.to.startsWith('session-')),
        isTrue,
      );
      expect(g.node(robot.id)!.detail, contains('Sesuai minatmu'));
    });

    test('kegiatan tanpa topik yang sama tersambung ke pusat dengan garis putus-putus', () {
      final g = buildMapGraph(
        profile: profile(interests: const ['seni'], goals: const []),
        tags: tags(),
        recs: recs(),
      );
      final links = g.edges.where((e) => e.to.startsWith('activity-')).toList();
      expect(links, isNotEmpty);
      expect(links.every((e) => e.from == 'me' && e.weak), isTrue);
    });

    test('tujuan terhubung lewat alasan rekomendasi', () {
      final g = buildMapGraph(
        profile: profile(interests: const [], goals: const ['cari-teman']),
        tags: tags(),
        recs: recs(),
      );
      // Alasan "Pas untuk tujuanmu (Perluas pertemanan)" menyebut label tag.
      final linked = g.edges.where((e) => e.from == 'goal-cari-teman').toList();
      expect(linked, isNotEmpty);
    });
  });

  group('batas dan kebersihan data', () {
    test('jumlah simpul dibatasi supaya peta tetap terbaca', () {
      final g = buildMapGraph(
        profile: profile(
          interests: [for (var i = 0; i < 30; i++) 'minat$i'],
          goals: [for (var i = 0; i < 9; i++) 'tujuan$i'],
        ),
        tags: tags(),
        recs: recs(40),
      );
      expect(
        g.ofKind(MapKind.interest).length + g.ofKind(MapKind.goal).length,
        lessThanOrEqualTo(8),
      );
      expect(g.ofKind(MapKind.activity).length, 8);
      expect(g.nodes.length, lessThanOrEqualTo(1 + 8 + 8 + 8));
    });

    test('duplikat dan teks kosong dibuang, dan kegiatan kembar hanya muncul sekali', () {
      final base = recs(1).first;
      final g = buildMapGraph(
        profile: profile(
          interests: const ['robotika', 'robotika', '', '  ', 'desain'],
          goals: const ['desain'],
        ),
        tags: tags(),
        recs: [base, base, base],
      );
      expect(g.ofKind(MapKind.interest).map((n) => n.slug), [
        'robotika',
        'desain',
      ]);
      expect(g.ofKind(MapKind.goal), isEmpty);
      expect(g.ofKind(MapKind.activity), hasLength(1));
    });

    test('id simpul unik dan setiap garis menghubungkan simpul yang ada', () {
      final g = buildMapGraph(profile: profile(), tags: tags(), recs: recs(12));
      final ids = g.nodes.map((n) => n.id).toList();
      expect(ids.toSet().length, ids.length);
      for (final e in g.edges) {
        expect(g.node(e.from), isNotNull, reason: e.from);
        expect(g.node(e.to), isNotNull, reason: e.to);
      }
    });

    test('semua titik ada di dalam lingkaran peta dan tidak bertumpuk', () {
      final g = buildMapGraph(profile: profile(), tags: tags(), recs: recs(30));
      for (final n in g.nodes) {
        expect(
          math.sqrt(n.x * n.x + n.y * n.y),
          lessThanOrEqualTo(1.0),
          reason: n.id,
        );
      }
      final activities = g.ofKind(MapKind.activity).toList();
      for (var i = 0; i < activities.length; i++) {
        for (var j = i + 1; j < activities.length; j++) {
          final d = math.sqrt(
            math.pow(activities[i].x - activities[j].x, 2) +
                math.pow(activities[i].y - activities[j].y, 2),
          );
          expect(
            d,
            greaterThan(0.2),
            reason: '${activities[i].id} dan ${activities[j].id}',
          );
        }
      }
    });

    test('hasilnya selalu sama untuk masukan yang sama', () {
      MapGraph build() =>
          buildMapGraph(profile: profile(), tags: tags(), recs: recs(6));
      final a = build(), b = build();
      expect(
        a.nodes.map((n) => (n.id, n.x, n.y)).toList(),
        b.nodes.map((n) => (n.id, n.x, n.y)).toList(),
      );
    });
  });

  group('jalur penjelasan', () {
    test('memilih kegiatan menyalakan asalnya sampai pusat dan sesinya, bukan yang lain', () {
      final g = buildMapGraph(profile: profile(), tags: tags(), recs: recs());
      final robot = g
          .ofKind(MapKind.activity)
          .firstWhere((n) => n.label.contains('Robot'));
      final path = g.pathOf(robot.id);
      expect(path, containsAll(['me', 'interest-robotika', robot.id]));
      expect(path.any((id) => id.startsWith('session-')), isTrue);
      expect(path, isNot(contains('interest-desain')));
    });

    test('memilih minat menyalakan kegiatan dan sesi turunannya', () {
      final g = buildMapGraph(profile: profile(), tags: tags(), recs: recs());
      final path = g.pathOf('interest-robotika');
      expect(path, contains('me'));
      expect(path.where((id) => id.startsWith('activity-')), isNotEmpty);
    });

    test('memilih pusat menyalakan semuanya', () {
      final g = buildMapGraph(profile: profile(), tags: tags(), recs: recs());
      expect(g.pathOf('me'), g.nodes.map((n) => n.id).toSet());
    });
  });

  group('sudut', () {
    test('rata-rata melingkar menangani batas 0/360', () {
      expect(circularMean([350, 10]).abs(), lessThan(1e-6));
      expect(angularDistance(350, 10), 20);
      expect(angularDistance(0, 180), 180);
    });

    test('penyebaran sudut menjaga jarak minimal dan urutan, dan tidak menyentuh yang sudah berjauhan', () {
      final far = spreadAngles([10.0, 100.0, 200.0, 300.0]);
      expect(far, [10.0, 100.0, 200.0, 300.0]);

      final clustered = [90.0, 92.0, 94.0, 96.0];
      final spread = spreadAngles(clustered);
      final sorted = [...spread]..sort();
      for (var i = 1; i < sorted.length; i++) {
        expect(sorted[i] - sorted[i - 1], greaterThanOrEqualTo(36 - 1e-6));
      }
      // Urutan asli terjaga dan gerombolannya tidak lari jauh dari tempat semula.
      expect(spread[0], lessThan(spread[1]));
      expect(spread[2], lessThan(spread[3]));
      expect(angularDistance(circularMean(spread), 93), lessThan(1));

      // Melewati batas 0/360 tetap berjarak.
      final wrap = spreadAngles([358.0, 2.0, 6.0]);
      for (var i = 0; i < wrap.length; i++) {
        for (var j = i + 1; j < wrap.length; j++) {
          expect(
            angularDistance(wrap[i], wrap[j]),
            greaterThanOrEqualTo(36 - 1e-6),
          );
        }
      }
      expect(spreadAngles(const []), isEmpty);
      expect(spreadAngles([123]), [123]);
    });

    test('jumlah titik banyak memakai jarak yang muat di lingkaran', () {
      final spread = spreadAngles(List.filled(12, 45.0));
      final sorted = [...spread]..sort();
      for (var i = 1; i < sorted.length; i++) {
        expect(sorted[i] - sorted[i - 1], closeTo(30, 1e-3));
      }
    });

    test('dua minat tidak sejajar lurus dengan pusat', () {
      final g = buildMapGraph(
        profile: profile(goals: const []),
        tags: tags(),
        recs: const [],
      );
      final a = g.node('interest-robotika')!, b = g.node('interest-desain')!;
      // Sejajar lurus berarti hasil kali silang dengan pusat (0,0) nol.
      expect((a.x * b.y - a.y * b.x).abs(), greaterThan(0.05));
    });
  });
}
