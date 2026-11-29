import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/state/loader.dart';
import '../../core/widgets/async_view.dart';
import '../../models/booking.dart';
import '../../models/passport_stamp.dart';
import '../../ui/avatar.dart';
import '../../ui/palette.dart';
import '../../ui/pixel_art.dart';
import '../../ui/sprites.dart';
import '../avatar/avatar_controller.dart';
import '../home/outfit.dart';
import '../matchmaker/profile_controller.dart';
import '../passport/passport_page.dart';
import '../progress/progress.dart';
import 'recap.dart';

const _night = Color(0xFF0A1030);
const _gold = Color(0xFFF9D56E);

typedef _Data = ({List<PassportStamp> stamps, List<Booking> bookings});

/// Rekap semester: kartu bergaya pixel yang bisa difoto layar atau disalin sebagai teks.
class RecapPage extends StatelessWidget {
  const RecapPage({super.key});

  @override
  Widget build(BuildContext context) {
    final repos = context.read<Repositories>();
    return ChangeNotifierProvider(
      create: (_) => Loader<_Data>(() async {
        final (stamps, bookings) = await (
          repos.passport.stamps(),
          repos.bookings.mine(),
        ).wait;
        return (stamps: stamps, bookings: bookings);
      })..load(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Rekap semester')),
        body: Consumer<Loader<_Data>>(
          builder: (context, loader, _) => AsyncView(
            state: loader.state,
            onRetry: loader.load,
            builder: (_Data data) => _RecapBody(data),
          ),
        ),
      ),
    );
  }
}

class _RecapBody extends StatefulWidget {
  const _RecapBody(this.data);
  final _Data data;

  @override
  State<_RecapBody> createState() => _RecapBodyState();
}

class _RecapBodyState extends State<_RecapBody> {
  RecapPeriod _period = RecapPeriod.semester;

  Future<void> _copy(Recap recap) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: recapText(recap)));
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'Ringkasan disalin. Tempel di story-mu, atau ambil tangkapan layar kartunya.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = context.read<Clock>()();
    final hasProfile = context.watch<ProfileController>().hasProfile;
    final avatar = context.watch<AvatarController>().spec;
    final progress = computeProgress(
      stamps: widget.data.stamps,
      bookings: widget.data.bookings,
      now: now,
      hasProfile: hasProfile,
    );
    final recap = computeRecap(
      stamps: widget.data.stamps,
      bookings: widget.data.bookings,
      now: now,
      progress: progress,
      period: _period,
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Semester ini'),
              selected: _period == RecapPeriod.semester,
              showCheckmark: false,
              onSelected: (_) => setState(() => _period = RecapPeriod.semester),
            ),
            ChoiceChip(
              label: const Text('Sejak awal'),
              selected: _period == RecapPeriod.all,
              showCheckmark: false,
              onSelected: (_) => setState(() => _period = RecapPeriod.all),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: RecapCard(recap: recap, avatar: avatar, progress: progress),
          ),
        ),
        const SizedBox(height: 16),
        if (recap.isEmpty)
          FilledButton(
            onPressed: () => context.go('/explore'),
            child: const Text('Cari kegiatan pertamamu'),
          )
        else ...[
          FilledButton(
            key: const Key('recap-copy'),
            onPressed: () => _copy(recap),
            child: const Text('Salin ringkasan'),
          ),
          const SizedBox(height: 8),
          Text(
            'Ringkasannya hanya berisi angka dan julukan, tanpa nama atau nama kegiatan.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}

/// Kartu rekap. Selalu bertema malam supaya tampil sama di mana pun difoto.
class RecapCard extends StatelessWidget {
  const RecapCard({
    super.key,
    required this.recap,
    required this.avatar,
    required this.progress,
  });

  final Recap recap;
  final AvatarSpec avatar;
  final Progress progress;

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    final unlocked = progress.achievements
        .where((a) => a.unlocked)
        .take(6)
        .toList();
    Widget stat(String value, String label) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
        ),
        child: Column(
          children: [
            Text(value, style: Type.pixelTitle(_gold, size: 26)),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: Type.eyebrow(const Color(0xFFC9D6FF)),
            ),
          ],
        ),
      ),
    );
    return Semantics(
      label:
          '${recap.label}: ${recap.title}. ${recap.stamps} stempel, ${recap.categories.length} kategori.',
      child: ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            children: [
              const Positioned.fill(
                child: CustomPaint(painter: _StarsPainter()),
              ),
              Container(
                color: _night.withValues(alpha: 0.0),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      recap.label.toUpperCase(),
                      style: Type.eyebrow(const Color(0xFFC9D6FF)),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        PixelAvatar(avatar, pixel: 5),
                        const SizedBox(width: 12),
                        PixelSprite(
                          Sprites.triHappy,
                          pixel: 5,
                          overlays: triOutfit(recap.level),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      recap.title,
                      textAlign: TextAlign.center,
                      style: Type.pixelTitle(Colors.white, size: 30),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Level ${recap.level} · ${recap.levelTitle}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: Type.body,
                        fontSize: 13.5,
                        color: Color(0xFFC9D6FF),
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (recap.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'Belum ada stempel di periode ini. Satu kegiatan sudah cukup untuk memulai!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: Type.body,
                            fontSize: 15,
                            color: Colors.white,
                            height: 1.4,
                          ),
                        ),
                      )
                    else ...[
                      Row(
                        children: [
                          stat('${recap.stamps}', 'STEMPEL'),
                          const SizedBox(width: 10),
                          stat('${recap.categories.length}', 'KATEGORI'),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          stat(
                            recap.hours == recap.hours.roundToDouble()
                                ? '${recap.hours.round()}'
                                : recap.hours.toStringAsFixed(1),
                            'JAM DICOBA',
                          ),
                          const SizedBox(width: 10),
                          stat(
                            '${recap.longestStreakWeeks}',
                            'MINGGU BERTURUT',
                          ),
                        ],
                      ),
                      if (recap.topCategory != null) ...[
                        const SizedBox(height: 14),
                        Text(
                          'Paling sering: ${recap.topCategory}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: Type.body,
                            fontSize: 14,
                            color: Colors.white,
                          ),
                        ),
                      ],
                      if (unlocked.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final a in unlocked)
                              PixelSprite(achievementArt(a.id), pixel: 3),
                          ],
                        ),
                      ],
                    ],
                    const SizedBox(height: 16),
                    Text(
                      'UNITRY',
                      textAlign: TextAlign.center,
                      style: Type.eyebrow(h.butter),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StarsPainter extends CustomPainter {
  const _StarsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    pixelRect(canvas, _night, 0, 0, size.width, size.height);
    final rng = math.Random(11);
    for (var i = 0; i < 60; i++) {
      final x = (rng.nextDouble() * size.width / 3).floorToDouble() * 3;
      final y = (rng.nextDouble() * size.height / 3).floorToDouble() * 3;
      final big = i % 9 == 0;
      pixelRect(
        canvas,
        Colors.white.withValues(alpha: big ? 0.9 : 0.4),
        x,
        y,
        big ? 3 : 2,
        big ? 3 : 2,
      );
    }
  }

  @override
  bool shouldRepaint(_StarsPainter old) => false;
}
