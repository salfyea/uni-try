import 'dart:math' as math;

import '../../core/format/wib.dart';
import '../../models/enums.dart';
import '../../models/profile.dart';
import '../../models/recommendation.dart';
import '../../models/tag.dart';

enum MapKind { me, interest, goal, activity, session }

class MapNode {
  const MapNode({
    required this.id,
    required this.kind,
    required this.label,
    required this.x,
    required this.y,
    this.detail = '',
    this.activityId,
    this.activityKind,
    this.slug,
  });

  final String id;
  final MapKind kind;
  final String label;

  /// Penjelasan singkat yang ditampilkan saat titik dipilih.
  final String detail;

  /// Koordinat -1..1 dengan pusat peta di (0, 0).
  final double x;
  final double y;
  final int? activityId;
  final ActivityKind? activityKind;
  final String? slug;
}

class MapEdge {
  const MapEdge(this.from, this.to, {this.weak = false});
  final String from;
  final String to;

  /// Garis putus-putus: kegiatan ini cocok tetapi tidak berbagi topik dengan minatmu.
  final bool weak;
}

class MapGraph {
  const MapGraph(this.nodes, this.edges);
  final List<MapNode> nodes;
  final List<MapEdge> edges;

  static const empty = MapGraph([], []);

  MapNode? node(String id) {
    for (final n in nodes) {
      if (n.id == id) return n;
    }
    return null;
  }

  Iterable<MapNode> ofKind(MapKind kind) => nodes.where((n) => n.kind == kind);

  /// Titik yang menjelaskan [id]: dirinya, asal-usulnya sampai pusat, dan turunannya.
  Set<String> pathOf(String id) {
    final lit = <String>{id};
    void up(String from) {
      for (final e in edges) {
        if (e.to == from && lit.add(e.from)) up(e.from);
      }
    }

    void down(String from) {
      for (final e in edges) {
        if (e.from == from && lit.add(e.to)) down(e.to);
      }
    }

    up(id);
    down(id);
    return lit;
  }

  bool lit(MapEdge e, Set<String> path) =>
      path.contains(e.from) && path.contains(e.to);
}

const _ringTopic = 0.36;
const _ringActivity = 0.68;
const _ringSession = 0.92;

double _rad(double degrees) => degrees * math.pi / 180;

/// Jarak sudut terpendek antara dua sudut (derajat), 0..180.
double angularDistance(double a, double b) {
  final d = (a - b).abs() % 360;
  return d > 180 ? 360 - d : d;
}

/// Rata-rata melingkar sudut (derajat), supaya 350 dan 10 menghasilkan 0 dan bukan 180.
double circularMean(List<double> degrees) {
  var sx = 0.0, sy = 0.0;
  for (final d in degrees) {
    sx += math.cos(_rad(d));
    sy += math.sin(_rad(d));
  }
  return math.atan2(sy, sx) * 180 / math.pi;
}

/// Menggeser sudut yang diinginkan seperlunya supaya tidak ada dua titik yang terlalu dekat,
/// tanpa mengubah urutan. Titik yang sudah berjauhan tidak disentuh, jadi kegiatan tetap
/// berada di dekat minat yang menjelaskannya.
List<double> spreadAngles(List<double> desired, {double minGap = 36}) {
  final n = desired.length;
  if (n == 0) return const [];
  if (n == 1) return [desired.first];
  final order = List.generate(n, (i) => i)
    ..sort((a, b) => (desired[a] % 360).compareTo(desired[b] % 360));
  final a = [for (final i in order) desired[i] % 360];
  final gap = math.min(minGap, 360 / n);
  for (var pass = 0; pass < 200; pass++) {
    var moved = false;
    for (var k = 0; k < n; k++) {
      final j = (k + 1) % n;
      final d = (a[j] - a[k]) + (j == 0 ? 360 : 0);
      if (d < gap - 1e-9) {
        final push = (gap - d) / 2;
        a[k] -= push;
        a[j] += push;
        moved = true;
      }
    }
    if (!moved) break;
  }
  final result = List<double>.filled(n, 0);
  for (var i = 0; i < n; i++) {
    result[order[i]] = ((a[i] % 360) + 360) % 360;
  }
  return result;
}

/// Membangun peta pribadi: kamu di tengah, minat dan tujuanmu di sekeliling,
/// lalu kegiatan yang cocok, lalu sesi berikutnya. Sengaja kecil supaya tetap terbaca.
MapGraph buildMapGraph({
  required Profile? profile,
  required List<Tag> tags,
  required List<Recommendation> recs,
  int maxTopics = 6,
  int maxGoals = 2,
  int maxActivities = 8,
}) {
  if (profile == null) return MapGraph.empty;
  final labels = {for (final t in tags) t.slug: t.label};
  String labelOf(String slug) => labels[slug] ?? slug.replaceAll('-', ' ');

  final nodes = <MapNode>[
    const MapNode(
      id: 'me',
      kind: MapKind.me,
      label: 'Kamu',
      x: 0,
      y: 0,
      detail: 'Kamu di tengah. Minat dan tujuanmu mengelilingi, lalu kegiatan yang cocok menyala di sekitarnya.',
    ),
  ];
  final edges = <MapEdge>[];

  // Lingkaran pertama: minat, lalu tujuan. Duplikat dan teks kosong dibuang.
  final seen = <String>{};
  final topics = <({String slug, MapKind kind})>[
    for (final s
        in profile.interests
            .where((s) => s.trim().isNotEmpty && seen.add(s))
            .take(maxTopics))
      (slug: s, kind: MapKind.interest),
    for (final s
        in profile.goals
            .where((s) => s.trim().isNotEmpty && seen.add(s))
            .take(maxGoals))
      (slug: s, kind: MapKind.goal),
  ];
  final topicAngle = <String, double>{};
  for (var i = 0; i < topics.length; i++) {
    final t = topics[i];
    // Dua titik di lingkaran penuh akan sejajar lurus dengan pusat; sebarkan sebagai huruf V.
    final angle = topics.length == 2
        ? (const [-145.0, -35.0][i] + 360) % 360
        : (-90 + i * 360 / topics.length) % 360;
    topicAngle[t.slug] = angle;
    nodes.add(
      MapNode(
        id: '${t.kind.name}-${t.slug}',
        kind: t.kind,
        label: labelOf(t.slug),
        slug: t.slug,
        x: _ringTopic * math.cos(_rad(angle)),
        y: _ringTopic * math.sin(_rad(angle)),
      ),
    );
    edges.add(MapEdge('me', '${t.kind.name}-${t.slug}'));
  }

  // Lingkaran kedua: kegiatan terbaik, satu simpul per kegiatan.
  final ranked = [...recs]..sort((a, b) => b.score.compareTo(a.score));
  final picked = <Recommendation>[];
  final activityIds = <int>{};
  for (final r in ranked) {
    if (picked.length >= maxActivities) break;
    if (activityIds.add(r.activity.id)) picked.add(r);
  }

  final links =
      <List<String>>[]; // simpul lingkaran pertama yang terhubung, per kegiatan
  final desired = <double>[];
  for (var i = 0; i < picked.length; i++) {
    final r = picked[i];
    final linked = <String>[
      for (final t in topics)
        if (r.activity.tags.contains(t.slug) ||
            (t.kind == MapKind.goal &&
                r.reasons.any(
                  (x) =>
                      x.toLowerCase().contains(labelOf(t.slug).toLowerCase()),
                )))
          '${t.kind.name}-${t.slug}',
    ];
    links.add(linked);
    final angles = [
      for (final t in topics)
        if (linked.contains('${t.kind.name}-${t.slug}')) topicAngle[t.slug]!,
    ];
    // Kegiatan tanpa topik yang sama diletakkan merata di sela-sela.
    desired.add(
      angles.isEmpty
          ? (-90 + 360 * (i + 0.5) / picked.length) % 360
          : circularMean(angles) % 360,
    );
  }
  final finalAngles = spreadAngles(desired);

  for (var i = 0; i < picked.length; i++) {
    final r = picked[i];
    final angle = finalAngles[i];
    final aid = 'activity-${r.activity.id}';
    final reasons = r.reasons.where((x) => x.trim().isNotEmpty).toList();
    nodes.add(
      MapNode(
        id: aid,
        kind: MapKind.activity,
        label: r.activity.title,
        activityId: r.activity.id,
        activityKind: r.activity.kind,
        detail: reasons.isEmpty
            ? r.activity.provider.name
            : '${r.activity.provider.name}. ${reasons.take(2).join('. ')}.',
        x: _ringActivity * math.cos(_rad(angle)),
        y: _ringActivity * math.sin(_rad(angle)),
      ),
    );
    if (links[i].isEmpty) {
      edges.add(MapEdge('me', aid, weak: true));
    } else {
      for (final from in links[i]) {
        edges.add(MapEdge(from, aid));
      }
    }
    final sessionAngle = angle + 7;
    final sid = 'session-${r.session.id}';
    nodes.add(
      MapNode(
        id: sid,
        kind: MapKind.session,
        label: formatWibDate(r.session.startsAt),
        activityId: r.activity.id,
        detail:
            '${formatWibRange(r.session.startsAt, r.session.endsAt)} · ${r.session.location}',
        x: _ringSession * math.cos(_rad(sessionAngle)),
        y: _ringSession * math.sin(_rad(sessionAngle)),
      ),
    );
    edges.add(MapEdge(aid, sid));
  }
  return MapGraph(nodes, edges);
}
