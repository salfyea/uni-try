import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/path_plan.dart';
import '../path/path_page.dart';
import '../../app.dart';
import '../../core/format/wib.dart';
import '../../core/state/async_state.dart';
import '../../core/state/loader.dart';
import '../../models/booking.dart';
import '../../models/enums.dart';
import '../../models/recommendation.dart';
import '../../ui/avatar.dart';
import '../../ui/cards.dart';
import '../../ui/palette.dart';
import '../../ui/pixel_art.dart';
import '../../ui/scene.dart';
import '../../ui/sprites.dart';
import '../../ui/widgets.dart';
import '../avatar/avatar_controller.dart';
import '../matchmaker/profile_controller.dart';
import '../notifications/notification_controller.dart';
import '../progress/progress_controller.dart';
import 'companion.dart';
import '../progress/level_card.dart';
import 'outfit.dart';

/// Beranda (M05): adegan kampus, kartu level, tantangan mingguan, jadwal hari ini, rekomendasi.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  @override
  void initState() {
    super.initState();
    // Profil yang gagal dimuat saat server baru bangun dicoba lagi saat Beranda dibuka.
    final profile = context.read<ProfileController>();
    if (profile.state is AsyncFailure) profile.load();
    context.read<ProgressController>().load();
  }

  @override
  Widget build(BuildContext context) {
    final repos = context.read<Repositories>();
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => Loader(repos.bookings.mine)..load(),
        ),
        ChangeNotifierProvider(
          create: (_) => Loader(repos.recommendations.fetch)..load(),
        ),
        ChangeNotifierProvider(
          create: (_) => NotificationController(repos.passport)..load(),
        ),
      ],
      child: Scaffold(
        body: ListView(
          padding: EdgeInsets.zero,
          children: const [
            _Hero(),
            Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LevelCard(),
                  SizedBox(height: 16),
                  _NextStep(),
                  _TrialCard(),
                  SizedBox(height: 16),
                  _Shortcuts(),
                  SizedBox(height: 28),
                  _Today(),
                  SizedBox(height: 28),
                  _Quests(),
                  SizedBox(height: 28),
                  _TopRecommendations(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Adegan kampus dengan tombol di atas dan ucapan maskot di bawah.
class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    final now = context.read<Clock>()();
    final mood = SceneMood.fromHour(wibHour(now));
    final avatar = context.watch<AvatarController>().spec;
    final progress = context.watch<ProgressController>().progress;
    final bookings = switch (context.watch<Loader<List<Booking>>>().state) {
      AsyncData(:final value) => value,
      _ => const <Booking>[],
    };
    final line = companionLine(
      progress: progress,
      bookings: bookings,
      now: now,
    );
    final top = MediaQuery.paddingOf(context).top;

    return CampusScene(
      mood: mood,
      paper: h.paper,
      mascotOverlays: triOutfit(progress.level),
      people: [
        avatar,
        AvatarSpec.fromSeed(1),
        AvatarSpec.fromSeed(2),
        AvatarSpec.fromSeed(5),
        AvatarSpec.fromSeed(8),
      ],
      overlay: LayoutBuilder(
        builder: (context, box) {
          final scale = box.maxWidth / 180;
          return Stack(
            children: [
              Positioned(
                top: top + 8,
                left: 12,
                right: 12,
                child: Row(
                  children: [
                    Flexible(
                      child: StatusPill(label: mood.label, dot: h.butter),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Scan check-in',
                      style: IconButton.styleFrom(
                        backgroundColor: h.card.withValues(alpha: 0.94),
                        side: BorderSide(color: h.line, width: 1.5),
                      ),
                      icon: PixelSprite(Sprites.scan, pixel: 2),
                      onPressed: () => context.push('/scan'),
                    ),
                    const SizedBox(width: 8),
                    const _NotificationButton(),
                  ],
                ),
              ),
              Positioned(
                left: 12,
                bottom: 30 * scale + 6,
                width: box.maxWidth * 0.62,
                child: SpeechBubble(
                  tailLeft: 28 * scale,
                  child: Text(
                    line,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(height: 1.3),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _NotificationButton extends StatelessWidget {
  const _NotificationButton();

  @override
  Widget build(BuildContext context) {
    final c = context.watch<NotificationController>();
    final h = context.hue;
    return IconButton(
      tooltip: 'Notifikasi',
      style: IconButton.styleFrom(
        backgroundColor: h.card.withValues(alpha: 0.94),
        side: BorderSide(color: h.line, width: 1.5),
      ),
      icon: Badge(
        isLabelVisible: c.unreadCount > 0,
        label: Text('${c.unreadCount}'),
        child: PixelSprite(Sprites.bell, pixel: 2),
      ),
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (sheetContext) => SafeArea(
          child: c.items.isEmpty
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PixelSprite(Sprites.triIdle, pixel: 3),
                      const SizedBox(height: 12),
                      const Text('Belum ada notifikasi.'),
                    ],
                  ),
                )
              : ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.only(bottom: 16),
                  children: [
                    for (final n in c.items)
                      ListTile(
                        leading: PixelSprite(
                          n.read ? Sprites.check : Sprites.bell,
                          pixel: 2,
                        ),
                        title: Text(n.message),
                        subtitle: Text(formatWib(n.createdAt)),
                        onTap: () async {
                          Navigator.of(sheetContext).pop();
                          if (!n.read) {
                            try {
                              await c.markRead(n.id);
                            } catch (_) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Gagal menandai notifikasi sudah dibaca.',
                                    ),
                                  ),
                                );
                              }
                            }
                          }
                          if (context.mounted) {
                            context.push('/tickets/${n.sessionId}');
                          }
                        },
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _Shortcuts extends StatelessWidget {
  const _Shortcuts();

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    // Yang bukan tab dibuka di atas Beranda supaya tombol kembali berfungsi.
    const pushed = {'/directory', '/story', '/map', '/oprec', '/open-house'};
    Widget tile(
      PixelArt art,
      String eyebrow,
      String title,
      String path,
      Color tint,
    ) => BentoTile(
      art: art,
      eyebrow: eyebrow,
      title: title,
      tint: tint,
      onTap: () =>
          pushed.contains(path) ? context.push(path) : context.go(path),
    );
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: tile(
                Sprites.compass,
                'Jelajah',
                'Cari kegiatan',
                '/explore',
                h.sky.withValues(alpha: 0.28),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: tile(
                Sprites.calendar,
                'Jadwal',
                'Sesi yang kamu ikuti',
                '/schedule',
                h.butter.withValues(alpha: 0.3),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: tile(
                Sprites.stamp,
                'Passport',
                'Stempel & lencana',
                '/passport',
                h.berry.withValues(alpha: 0.22),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: tile(
                Sprites.book,
                'Direktori',
                'UKM & komunitas ITB',
                '/directory',
                h.lilac.withValues(alpha: 0.3),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: tile(
                Sprites.sparkle,
                'Cari lewat cerita',
                'Ceritakan maumu',
                '/story',
                h.mint.withValues(alpha: 0.3),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: tile(
                Sprites.star,
                'Peta Minat',
                'Lihat yang cocok',
                '/map',
                h.butter.withValues(alpha: 0.3),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        tile(
          Sprites.flag,
          'Kalender oprec',
          'Yang dibuka dan yang akan datang',
          '/oprec',
          h.coral.withValues(alpha: 0.22),
        ),
        const SizedBox(height: 12),
        tile(
          Sprites.pin,
          'Open House Unit',
          'Pindai booth, kumpulkan stempel',
          '/open-house',
          h.mint.withValues(alpha: 0.3),
        ),
      ],
    );
  }
}

/// Bagian kecil di Beranda: gagal memuat cukup ditampilkan sebaris dengan tombol ulang.
Widget _compact<T>(
  AsyncState<T> state,
  VoidCallback retry,
  Widget Function(T) builder,
) => switch (state) {
  AsyncLoading() => const Padding(
    padding: EdgeInsets.symmetric(vertical: 12),
    child: LinearProgressIndicator(),
  ),
  AsyncFailure(:final message) => Row(
    children: [
      Expanded(child: Text(message)),
      TextButton(onPressed: retry, child: const Text('Coba lagi')),
    ],
  ),
  AsyncData(:final value) => builder(value),
};

class _Today extends StatelessWidget {
  const _Today();

  @override
  Widget build(BuildContext context) {
    final loader = context.watch<Loader<List<Booking>>>();
    final now = context.read<Clock>()();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(eyebrow: 'Jadwalmu', title: 'Hari ini'),
        const SizedBox(height: 12),
        _compact(loader.state, loader.load, (List<Booking> all) {
          final today =
              all
                  .where(
                    (b) =>
                        b.status == BookingStatus.booked &&
                        b.session.endsAt.isAfter(now) &&
                        isSameWibDay(b.session.startsAt, now),
                  )
                  .toList()
                ..sort(
                  (a, b) => a.session.startsAt.compareTo(b.session.startsAt),
                );
          if (today.isEmpty) {
            return SoftCard(
              child: Row(
                children: [
                  PixelSprite(Sprites.sparkle, pixel: 3),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Tidak ada kegiatan hari ini.',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ),
                ],
              ),
            );
          }
          return Column(
            children: [
              for (final b in today) ...[
                ListingCard(
                  eyebrow: b.session.isCancelled
                      ? 'Dibatalkan'
                      : b.session.startsAt.isAfter(now)
                      ? 'Mulai ${formatCountdown(b.session.startsAt.difference(now))}'
                      : 'Sedang berlangsung',
                  title: b.activity.title,
                  lines: [
                    b.session.isCancelled
                        ? 'Dibatalkan (${b.session.cancelReason ?? '-'})'
                        : formatWibRange(b.session.startsAt, b.session.endsAt),
                  ],
                  leading: PixelSprite(
                    b.session.isCancelled ? Sprites.flag : Sprites.ticket,
                    pixel: 3,
                  ),
                  onTap: () => context.push('/tickets/${b.session.id}'),
                ),
                const SizedBox(height: 10),
              ],
            ],
          );
        }),
      ],
    );
  }
}

/// Tantangan mingguan, dihitung dari booking dan kehadiran minggu ini.
class _Quests extends StatelessWidget {
  const _Quests();

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    final p = context.watch<ProgressController>().progress;
    if (p.quests.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          eyebrow: 'Minggu ini',
          title: 'Tantangan',
          action: Text(
            '${p.questsDone}/${p.quests.length}',
            style: Type.eyebrow(h.forest),
          ),
        ),
        const SizedBox(height: 12),
        SoftCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            children: [
              for (final q in p.quests)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: q.done
                            ? PixelSprite(Sprites.check, pixel: 2)
                            : DecoratedBox(
                                decoration: BoxDecoration(
                                  border: Border.all(color: h.line, width: 2),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          q.title,
                          style: Theme.of(context).textTheme.bodyLarge
                              ?.copyWith(
                                color: q.done ? h.muted : h.ink,
                                decoration: q.done
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TopRecommendations extends StatelessWidget {
  const _TopRecommendations();

  @override
  Widget build(BuildContext context) {
    final loader = context.watch<Loader<List<Recommendation>>>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          eyebrow: 'Cocok buatmu',
          title: 'Rekomendasi untukmu',
          action: TextButton(
            onPressed: () => context.push('/recommendations'),
            child: const Text('Lihat semua'),
          ),
        ),
        const SizedBox(height: 12),
        _compact(loader.state, loader.load, (List<Recommendation> recs) {
          if (recs.isEmpty) return const Text('Belum ada rekomendasi.');
          return Column(
            children: [
              for (final r in recs.take(3)) ...[
                ListingCard(
                  eyebrow: r.activity.provider.name,
                  title: r.activity.title,
                  lines: [formatWibRange(r.session.startsAt, r.session.endsAt)],
                  leading: PixelSprite(Sprites.star, pixel: 3),
                  onTap: () => context.push('/activities/${r.activity.id}'),
                ),
                const SizedBox(height: 10),
              ],
            ],
          );
        }),
      ],
    );
  }
}

/// Satu langkah berikutnya dari Peta Jalur. Pelengkap: gagal dimuat berarti tidak tampil.
class _NextStep extends StatefulWidget {
  const _NextStep();

  @override
  State<_NextStep> createState() => _NextStepState();
}

class _NextStepState extends State<_NextStep> {
  late final Future<PathStep?> _step = loadPath(context.read<Repositories>())
      .then<PathStep?>(
        (p) => p.allSteps
            .where(
              (s) =>
                  s.state == PathStepState.open ||
                  s.state == PathStepState.saved,
            )
            .firstOrNull,
      )
      .catchError((_) => null);

  @override
  Widget build(BuildContext context) => FutureBuilder<PathStep?>(
    future: _step,
    builder: (context, snapshot) {
      final step = snapshot.data;
      if (step == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Eyebrow('Langkah berikutnya'),
              const SizedBox(height: 4),
              Text(step.title, style: Theme.of(context).textTheme.titleMedium),
              if (step.why.isNotEmpty) Text(step.why.first),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => context.push('/path'),
                  child: const Text('Lihat jalurmu'),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _TrialCard extends StatelessWidget {
  const _TrialCard();

  @override
  Widget build(BuildContext context) => SoftCard(
    onTap: () => context.push('/trial'),
    child: Row(
      children: [
        PixelSprite(Sprites.cobaStamp, pixel: 3),
        const SizedBox(width: 12),
        const Expanded(child: Text('Coba kelas 5 menit')),
        const Icon(Icons.chevron_right),
      ],
    ),
  );
}
