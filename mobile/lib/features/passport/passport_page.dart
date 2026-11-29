import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/format/wib.dart';
import '../../core/state/async_state.dart';
import '../../core/state/loader.dart';
import '../../models/passport_stamp.dart';
import '../../ui/palette.dart';
import '../../ui/pixel_art.dart';
import '../../ui/pixel_border.dart';
import '../../ui/sprites.dart';
import '../../ui/widgets.dart';
import '../progress/level_card.dart';
import '../progress/progress.dart';
import '../progress/progress_controller.dart';
import '../../models/open_house.dart';

/// Gambar dan warna stempel menurut kategori; kategori yang sama selalu tampil sama.
({PixelArt art, Color color}) stampStyle(String category, Hue h) {
  final styles = [
    (art: Sprites.star, color: h.butter),
    (art: Sprites.heart, color: h.berry),
    (art: Sprites.compass, color: h.sky),
    (art: Sprites.bolt, color: h.lilac),
    (art: Sprites.medal, color: h.mint),
    (art: Sprites.book, color: h.coral),
  ];
  var hash = 0;
  for (final c in category.toLowerCase().codeUnits) {
    hash = (hash * 31 + c) & 0x7fffffff;
  }
  return styles[hash % styles.length];
}

PixelArt achievementArt(String id) => switch (id) {
  'first' => Sprites.star,
  'colors' => Sprites.compass,
  'regular' => Sprites.medal,
  'reflect' => Sprites.book,
  'planner' => Sprites.calendar,
  _ => Sprites.pin,
};

/// Passport (M13): buku stempel dari kegiatan yang sudah dicoba, level, dan lencana.
/// Bukan sertifikat.
class PassportPage extends StatefulWidget {
  const PassportPage({super.key});

  @override
  State<PassportPage> createState() => _PassportPageState();
}

class _PassportPageState extends State<PassportPage> {
  @override
  void initState() {
    super.initState();
    context.read<ProgressController>().load();
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => Loader(() async {
      final stamps = await context.read<Repositories>().passport.stamps();
      return stamps..sort((a, b) => b.attendedAt.compareTo(a.attendedAt));
    })..load(),
    child: Scaffold(
      appBar: AppBar(title: const Text('Passport')),
      body: Consumer<Loader<List<PassportStamp>>>(
        builder: (context, loader, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            const LevelCard(),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                key: const Key('open-recap'),
                onPressed: () => context.push('/recap'),
                child: const Text('Rekap semester'),
              ),
            ),
            const SizedBox(height: 28),
            ..._stampBook(context, loader),
            const _BoothStamps(),
            const _TrialStamps(),
            const SizedBox(height: 28),
            const _Badges(),
          ],
        ),
      ),
    ),
  );

  List<Widget> _stampBook(
    BuildContext context,
    Loader<List<PassportStamp>> loader,
  ) {
    return switch (loader.state) {
      AsyncLoading() => const [SizedBox(height: 180, child: PixelLoader())],
      AsyncFailure(:final message) => [
        const SectionHeader(eyebrow: 'Buku stempel'),
        const SizedBox(height: 12),
        Text(message),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(
            onPressed: loader.load,
            child: const Text('Coba lagi'),
          ),
        ),
      ],
      AsyncData(:final value) => [
        SectionHeader(
          eyebrow: 'Buku stempel',
          title: '${value.length} stempel',
        ),
        const SizedBox(height: 4),
        Text(
          'Riwayat kegiatan yang sudah kamu coba.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 14),
        if (value.isEmpty) ...[
          SoftCard(
            child: Column(
              children: [
                PixelSprite(Sprites.triIdle, pixel: 4),
                const SizedBox(height: 10),
                Text(
                  'Belum ada stempel. Yuk coba satu kegiatan!',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () => context.go('/explore'),
                  child: const Text('Jelajah'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        _StampGrid(value),
      ],
    };
  }
}

class _StampGrid extends StatelessWidget {
  const _StampGrid(this.stamps);
  final List<PassportStamp> stamps;

  @override
  Widget build(BuildContext context) {
    // Baris terakhir diisi tempat kosong bertanda "?" supaya terlihat ada yang bisa dikejar.
    final slots = ((stamps.length + 3) ~/ 3) * 3;
    return LayoutBuilder(
      builder: (context, box) {
        const gap = 12.0;
        final w = (box.maxWidth - gap * 2) / 3;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (var i = 0; i < slots; i++)
              SizedBox(
                width: w,
                height: w * 1.15,
                child: i < stamps.length
                    ? _StampTile(stamps[i], i)
                    : const _EmptySlot(),
              ),
          ],
        );
      },
    );
  }
}

class _StampTile extends StatelessWidget {
  const _StampTile(this.stamp, this.index);
  final PassportStamp stamp;
  final int index;

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    final style = stampStyle(stamp.category, h);
    // Miring sedikit seperti dicap tangan; arah dan besarnya tetap untuk stempel yang sama.
    final tilt = ((stamp.sessionId * 7 + index) % 5 - 2) * 0.018;
    return Semantics(
      button: true,
      label:
          '${stamp.activityTitle}, ${stamp.providerName} · ${stamp.category}, ${formatWibDate(stamp.attendedAt)}',
      child: Transform.rotate(
        angle: tilt,
        child: Material(
          color: style.color.withValues(alpha: 0.22),
          shape: PixelBorder(
            step: 5,
            side: BorderSide(color: style.color, width: 3),
          ),
          clipBehavior: Clip.hardEdge,
          child: InkWell(
            onTap: () => _detail(context, style),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
              child: Column(
                children: [
                  Expanded(
                    child: Center(child: PixelSprite(style.art, pixel: 5)),
                  ),
                  Text(
                    stamp.activityTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: h.ink,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatWibDate(stamp.attendedAt).toUpperCase(),
                    style: Type.eyebrow(h.muted).copyWith(fontSize: 9),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _detail(BuildContext context, ({PixelArt art, Color color}) style) =>
      showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          icon: PixelSprite(style.art, pixel: 5),
          title: Text(stamp.activityTitle, textAlign: TextAlign.center),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${stamp.providerName} · ${stamp.category}',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(formatWib(stamp.attendedAt), textAlign: TextAlign.center),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
}

class _EmptySlot extends StatelessWidget {
  const _EmptySlot();

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: PixelBorder(step: 5, side: BorderSide(color: h.line, width: 2)),
      ),
      child: Center(child: Text('?', style: Type.pixelTitle(h.line, size: 28))),
    );
  }
}

class _Badges extends StatelessWidget {
  const _Badges();

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    final p = context.watch<ProgressController>().progress;
    if (p.achievements.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          eyebrow: 'Koleksi',
          title: 'Lencana',
          action: Text(
            '${p.unlockedCount}/${p.achievements.length}',
            style: Type.eyebrow(h.forest),
          ),
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, box) {
            const gap = 12.0;
            final w = (box.maxWidth - gap * 2) / 3;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final a in p.achievements)
                  SizedBox(width: w, child: _BadgeTile(a)),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile(this.a);
  final Achievement a;

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    return Semantics(
      button: true,
      label:
          '${a.title}, ${a.unlocked ? 'terbuka' : 'terkunci, ${a.current} dari ${a.target}'}',
      child: SoftCard(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
        color: a.unlocked ? h.card : h.sunken,
        onTap: () => showDialog<void>(
          context: context,
          builder: (dialog) => AlertDialog(
            icon: PixelSprite(
              achievementArt(a.id),
              pixel: 5,
              silhouette: a.unlocked ? null : h.line,
            ),
            title: Text(a.title, textAlign: TextAlign.center),
            content: Text(
              a.unlocked
                  ? 'Terbuka! ${a.hint}.'
                  : '${a.hint}. Progres ${a.current}/${a.target}.',
              textAlign: TextAlign.center,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: const Text('Tutup'),
              ),
            ],
          ),
        ),
        child: Column(
          children: [
            SizedBox(
              height: 40,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  PixelSprite(
                    achievementArt(a.id),
                    pixel: 3,
                    silhouette: a.unlocked ? null : h.line,
                  ),
                  if (!a.unlocked)
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: PixelSprite(Sprites.lock, pixel: 1.5),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              a.title,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: a.unlocked ? h.ink : h.muted,
                fontWeight: FontWeight.w600,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Stempel dari booth Open House Unit. Bagian pelengkap: kalau gagal dimuat atau kosong, tidak tampil.
class _BoothStamps extends StatefulWidget {
  const _BoothStamps();

  @override
  State<_BoothStamps> createState() => _BoothStampsState();
}

class _BoothStampsState extends State<_BoothStamps> {
  late final Future<List<BoothVisit>> _visits = context
      .read<Repositories>()
      .openHouses
      .myVisits()
      .catchError((_) => <BoothVisit>[]);

  @override
  Widget build(BuildContext context) => FutureBuilder<List<BoothVisit>>(
    future: _visits,
    builder: (context, snapshot) {
      final visits = snapshot.data ?? const <BoothVisit>[];
      if (visits.isEmpty) return const SizedBox.shrink();
      final h = context.hue;
      return Padding(
        padding: const EdgeInsets.only(top: 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              eyebrow: 'Open House Unit',
              title: '${visits.length} stempel booth',
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final v in visits)
                  Container(
                    key: Key('booth-stamp-${v.boothId}'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: h.mint.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: h.mint, width: 1.5),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PixelSprite(Sprites.flag, pixel: 2),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            v.providerName,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

/// Trial Class yang sudah dicoba. Pelengkap seperti stempel booth: kosong berarti tidak tampil.
class _TrialStamps extends StatefulWidget {
  const _TrialStamps();

  @override
  State<_TrialStamps> createState() => _TrialStampsState();
}

class _TrialStampsState extends State<_TrialStamps> {
  late final Future<List<String>> _titles = _load();

  Future<List<String>> _load() async {
    try {
      final trials = context.read<Repositories>().trials;
      final (attempts, lessons) = await (
        trials.attempts(),
        trials.lessons(),
      ).wait;
      final byId = {for (final l in lessons) l.id: l.title};
      return [for (final a in attempts) ?byId[a.lessonId]];
    } catch (_) {
      return const [];
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<String>>(
    future: _titles,
    builder: (context, snapshot) {
      final titles = snapshot.data ?? const <String>[];
      if (titles.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              eyebrow: 'Coba dulu',
              title: '${titles.length} kelas dicoba',
            ),
            const SizedBox(height: 12),
            for (final t in titles)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: PixelSprite(Sprites.cobaStamp, pixel: 3),
                title: Text(t),
                subtitle: const Text('Stempel Trial'),
              ),
          ],
        ),
      );
    },
  );
}
