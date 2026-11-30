import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/state/async_state.dart';
import '../../core/state/loader.dart';
import '../../core/widgets/async_view.dart';
import '../../models/enums.dart';
import '../../models/recommendation.dart';
import '../../models/tag.dart';
import '../../ui/avatar.dart';
import '../../ui/palette.dart';
import '../../ui/pixel_art.dart';
import '../../ui/sprites.dart';
import '../../ui/widgets.dart';
import '../avatar/avatar_controller.dart';
import '../matchmaker/profile_controller.dart';
import 'map_graph.dart';

const _sky = Color(0xFF0A1030);
const _lit = Color(0xFFF9D56E);

/// Peta Minat: kamu di tengah, minat dan tujuanmu mengelilingi, kegiatan yang cocok menyala
/// di sekitarnya, dan sesi berikutnya menjadi titik kecil. Ketuk satu titik untuk melihat jalurnya.
class InterestMapPage extends StatefulWidget {
  const InterestMapPage({super.key});

  @override
  State<InterestMapPage> createState() => _InterestMapPageState();
}

class _InterestMapPageState extends State<InterestMapPage> {
  @override
  void initState() {
    super.initState();
    context.read<ProfileController>().ensureTags();
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) =>
        Loader(context.read<Repositories>().recommendations.fetch)..load(),
    child: Scaffold(
      appBar: AppBar(title: const Text('Peta Minat')),
      body: Consumer<Loader<List<Recommendation>>>(
        builder: (context, loader, _) => AsyncView(
          state: loader.state,
          onRetry: loader.load,
          builder: (List<Recommendation> recs) => _MapView(recs),
        ),
      ),
    ),
  );
}

class _MapView extends StatefulWidget {
  const _MapView(this.recs);
  final List<Recommendation> recs;

  @override
  State<_MapView> createState() => _MapViewState();
}

class _MapViewState extends State<_MapView> {
  String _selected = 'me';
  Timer? _timer;
  int _tick = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timer?.cancel();
    _timer = PixelMotion.of(context)
        ? Timer.periodic(const Duration(milliseconds: 450), (_) {
            if (mounted) setState(() => _tick++);
          })
        : null;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileController>();
    final avatar = context.watch<AvatarController>().spec;
    final tags = switch (profile.tags) {
      AsyncData<List<Tag>>(:final value) => value,
      _ => const <Tag>[],
    };
    final graph = buildMapGraph(
      profile: profile.profile,
      tags: tags,
      recs: widget.recs,
    );

    if (graph.nodes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PixelSprite(Sprites.triIdle, pixel: 3),
              const SizedBox(height: 12),
              const Text(
                'Isi kuis minat dulu supaya petamu bisa dibuat.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.push('/quiz'),
                child: const Text('Isi kuis'),
              ),
            ],
          ),
        ),
      );
    }

    final selected = graph.node(_selected) ?? graph.node('me')!;
    final path = graph.pathOf(selected.id);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: AspectRatio(
              aspectRatio: 1,
              child: LayoutBuilder(
                builder: (context, box) => _Sky(
                  graph: graph,
                  avatar: avatar,
                  size: box.biggest,
                  selectedId: selected.id,
                  path: path,
                  tick: _tick,
                  onSelect: (id) => setState(() => _selected = id),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        _Panel(node: selected, graph: graph),
        if (widget.recs.isEmpty) ...[
          const SizedBox(height: 12),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Belum ada kegiatan yang cocok dengan minatmu.'),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () => context.push('/quiz'),
                  child: const Text('Ubah preferensi'),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

String _kindLabel(MapKind kind) => switch (kind) {
  MapKind.me => 'Kamu',
  MapKind.interest => 'Minat',
  MapKind.goal => 'Tujuan',
  MapKind.activity => 'Kegiatan',
  MapKind.session => 'Sesi berikutnya',
};

class _Sky extends StatelessWidget {
  const _Sky({
    required this.graph,
    required this.avatar,
    required this.size,
    required this.selectedId,
    required this.path,
    required this.tick,
    required this.onSelect,
  });

  final MapGraph graph;
  final AvatarSpec avatar;
  final Size size;
  final String selectedId;
  final Set<String> path;
  final int tick;
  final ValueChanged<String> onSelect;

  Offset _at(MapNode n) {
    final r = size.width / 2 - 30;
    return Offset(size.width / 2 + n.x * r, size.height / 2 + n.y * r);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Stack(
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: CustomPaint(
                painter: _SkyPainter(graph, path, size, tick, _at),
              ),
            ),
          ),
          for (final n in graph.nodes) _node(context, n, h),
        ],
      ),
    );
  }

  Widget _node(BuildContext context, MapNode n, Hue h) {
    final at = _at(n);
    final isSelected = n.id == selectedId;
    final glow = path.contains(n.id);
    final art = switch (n.kind) {
      MapKind.me => null,
      MapKind.interest => Sprites.star,
      MapKind.goal => Sprites.medal,
      MapKind.activity =>
        n.activityKind == ActivityKind.meetup ? Sprites.heart : Sprites.bolt,
      MapKind.session => Sprites.coin,
    };
    final pixel = n.kind == MapKind.session ? 2.0 : 3.0;
    final width = n.kind == MapKind.me
        ? 48.0
        : (n.kind == MapKind.session ? 36.0 : 84.0);
    final showLabel =
        n.kind != MapKind.me && (n.kind != MapKind.session || isSelected);
    final label = n.label.length > 13
        ? '${n.label.substring(0, 12)}…'
        : n.label;
    return Positioned(
      left: at.dx - width / 2,
      // Pusat ikon tepat di ujung garis hubung.
      top: at.dy - 22,
      width: width,
      child: Semantics(
        button: true,
        selected: isSelected,
        label: '${_kindLabel(n.kind)}, ${n.label}',
        child: GestureDetector(
          key: Key('map-${n.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => onSelect(n.id),
          child: ExcludeSemantics(
            child: Opacity(
              opacity: glow ? 1 : 0.3,
              child: SizedBox(
                height: 62,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      decoration: isSelected
                          ? BoxDecoration(
                              border: Border.all(color: _lit, width: 2),
                              borderRadius: BorderRadius.circular(8),
                            )
                          : null,
                      padding: const EdgeInsets.all(2),
                      child: n.kind == MapKind.me
                          ? PixelAvatar(avatar, pixel: 2.5)
                          : PixelSprite(art!, pixel: pixel),
                    ),
                    if (showLabel)
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: Type.body,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                          height: 1.2,
                          shadows: [
                            Shadow(color: _sky, blurRadius: 3),
                            Shadow(color: _sky, blurRadius: 6),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SkyPainter extends CustomPainter {
  _SkyPainter(this.graph, this.path, this.size, this.tick, this.at);

  final MapGraph graph;
  final Set<String> path;
  final Size size;
  final int tick;
  final Offset Function(MapNode) at;

  @override
  void paint(Canvas canvas, Size _) {
    pixelRect(canvas, _sky, 0, 0, size.width, size.height);
    final rng = math.Random(5);
    for (var i = 0; i < 70; i++) {
      final x = (rng.nextDouble() * size.width / 3).floorToDouble() * 3;
      final y = (rng.nextDouble() * size.height / 3).floorToDouble() * 3;
      final big = i % 11 == 0;
      if ((tick + i) % 7 == 0) {
        continue;
      }
      pixelRect(
        canvas,
        Colors.white.withValues(alpha: big ? 0.9 : 0.45),
        x,
        y,
        big ? 3 : 2,
        big ? 3 : 2,
      );
    }
    // Lingkaran panduan putus-putus.
    final r = size.width / 2 - 30;
    final center = Offset(size.width / 2, size.height / 2);
    for (final ring in const [0.36, 0.68, 0.92]) {
      for (var a = 0; a < 360; a += 6) {
        final p =
            center +
            Offset(math.cos(a * math.pi / 180), math.sin(a * math.pi / 180)) *
                (ring * r);
        pixelRect(
          canvas,
          Colors.white.withValues(alpha: 0.1),
          p.dx.floorToDouble(),
          p.dy.floorToDouble(),
          2,
          2,
        );
      }
    }
    // Garis hubung: menyala bila ikut menjelaskan titik terpilih, redup bila tidak.
    for (final e in graph.edges) {
      final from = graph.node(e.from), to = graph.node(e.to);
      if (from == null || to == null) {
        continue;
      }
      final a = at(from), b = at(to);
      final on = graph.lit(e, path);
      final length = (b - a).distance;
      final step = e.weak ? 12.0 : 7.0;
      final count = (length / step).floor();
      for (var i = 1; i < count; i++) {
        final p = Offset.lerp(a, b, i / count)!;
        pixelRect(
          canvas,
          on ? _lit : Colors.white.withValues(alpha: 0.12),
          p.dx.floorToDouble(),
          p.dy.floorToDouble(),
          on ? 3 : 2,
          on ? 3 : 2,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_SkyPainter old) =>
      old.tick != tick ||
      old.path != path ||
      old.graph != graph ||
      old.size != size;
}

class _Panel extends StatelessWidget {
  const _Panel({required this.node, required this.graph});
  final MapNode node;
  final MapGraph graph;

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    final text = Theme.of(context).textTheme;
    final activity = node.activityId;
    final children = switch (node.kind) {
      MapKind.interest || MapKind.goal => [
        for (final e in graph.edges)
          if (e.from == node.id) graph.node(e.to)!.label,
      ],
      _ => const <String>[],
    };
    final detail = switch (node.kind) {
      MapKind.interest || MapKind.goal =>
        children.isEmpty
            ? 'Belum ada kegiatan yang cocok dengan ini.'
            : '${children.length} kegiatan cocok, yaitu ${children.join(', ')}.',
      _ => node.detail,
    };
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Eyebrow(_kindLabel(node.kind)),
          const SizedBox(height: 4),
          Text(
            node.kind == MapKind.me ? 'Peta minatmu' : node.label,
            style: text.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(detail, key: const Key('map-detail'), style: text.bodyMedium),
          if (node.kind == MapKind.me) ...[
            const SizedBox(height: 8),
            Text(
              'Ketuk satu titik untuk melihat kenapa ia muncul.',
              style: text.bodySmall?.copyWith(color: h.muted),
            ),
          ],
          if (activity != null) ...[
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('map-open'),
              onPressed: () => context.push('/activities/$activity'),
              child: Text(
                node.kind == MapKind.session
                    ? 'Lihat kegiatan dan daftar'
                    : 'Lihat kegiatan',
              ),
            ),
          ],
        ],
      ),
    );
  }
}
