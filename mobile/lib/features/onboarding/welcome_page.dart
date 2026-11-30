import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../ui/palette.dart';
import '../../ui/pixel_art.dart';
import '../../ui/sprites.dart';
import 'welcome_gate.dart';

/// Sambutan tiga kartu untuk perangkat yang baru memasang UniTRY: apa itu "coba dulu",
/// bagaimana caranya, dan apa hasilnya. Bisa dilewati kapan saja.
class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

enum _Art { tri, plan, stamps }

class _Slide {
  const _Slide(this.eyebrow, this.title, this.body, this.art);
  final String eyebrow, title, body;
  final _Art art;
}

const _slides = [
  _Slide(
    'Halo, ini UniTRY',
    'Coba dulu, gabung belakangan',
    'Bingung mau masuk UKM mana? Rasakan dulu kegiatannya lewat sesi singkat, tanpa komitmen di awal.',
    _Art.tri,
  ),
  _Slide(
    'Cara mainnya',
    'Sesi 20 sampai 60 menit',
    'Jawab kuis singkat bersama Tri, lalu pilih sesi yang cocok dengan minat dan jadwalmu. Booking dalam sekali ketuk.',
    _Art.plan,
  ),
  _Slide(
    'Hasilnya',
    'Kumpulkan stempel Passport',
    'Setiap sesi yang kamu hadiri jadi stempel. Dari situ kelihatan mana yang paling pas, dan kamu gabung kalau sudah yakin.',
    _Art.stamps,
  ),
];

class _WelcomePageState extends State<WelcomePage> {
  final _controller = PageController();
  int _page = 0;

  bool get _last => _page == _slides.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _leave(String route) {
    // Menyimpan ingatan tidak boleh menahan pengguna; kalau gagal, sambutan tampil lagi nanti.
    unawaited(context.read<WelcomeGate>().dismiss());
    context.go(route);
  }

  void _next() {
    if (_last) {
      _leave('/register');
      return;
    }
    final reduce = MediaQuery.disableAnimationsOf(context);
    _controller.nextPage(
      duration: reduce ? Duration.zero : const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                    child: TextButton(
                      key: const Key('welcome-skip'),
                      onPressed: () => _leave('/login'),
                      child: const Text('Lewati'),
                    ),
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: _slides.length,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (_, i) {
                      final s = _slides[i];
                      return LayoutBuilder(
                        builder: (_, box) => SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: box.maxHeight,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _Stage(art: s.art, active: i == _page),
                                const SizedBox(height: 28),
                                Text(
                                  s.eyebrow.toUpperCase(),
                                  style: Type.eyebrow(h.forest),
                                ),
                                const SizedBox(height: 8),
                                Semantics(
                                  header: true,
                                  child: Text(
                                    s.title,
                                    style: text.headlineMedium,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  s.body,
                                  style: text.bodyLarge?.copyWith(
                                    color: h.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < _slides.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: i == _page ? 22 : 8,
                        height: 8,
                        color: i == _page ? h.forest : h.line,
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      key: const Key('welcome-next'),
                      onPressed: _next,
                      child: Text(_last ? 'Mulai, daftar dulu' : 'Lanjut'),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextButton(
                    key: const Key('welcome-login'),
                    onPressed: () => _leave('/login'),
                    child: const Text('Sudah punya akun? Masuk'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Panggung ilustrasi: Tri dan beberapa benda yang melayang pelan.
class _Stage extends StatefulWidget {
  const _Stage({required this.art, required this.active});
  final _Art art;
  final bool active;

  @override
  State<_Stage> createState() => _StageState();
}

class _StageState extends State<_Stage> with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  );

  void _sync() {
    final animate = PixelMotion.of(context) && widget.active;
    if (animate && !_t.isAnimating) {
      _t.repeat();
    } else if (!animate && _t.isAnimating) {
      _t.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Stage old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  /// Naik turun dua langkah piksel, dibulatkan supaya tetap tajam.
  double _bob(double phase) =>
      (math.sin((_t.value + phase) * 2 * math.pi) * 2).roundToDouble() * 3;

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    final (bg, items) = switch (widget.art) {
      _Art.tri => (
        h.sky,
        [
          (Sprites.sparkle, const Offset(-96, -54), 0.0),
          (Sprites.star, const Offset(92, -40), 0.3),
          (Sprites.heart, const Offset(-84, 34), 0.6),
        ],
      ),
      _Art.plan => (
        h.lilac,
        [
          (Sprites.calendar, const Offset(-98, -40), 0.0),
          (Sprites.pin, const Offset(96, -48), 0.35),
          (Sprites.ticket, const Offset(92, 36), 0.7),
        ],
      ),
      _Art.stamps => (
        h.butter,
        [
          (Sprites.stamp, const Offset(-98, -38), 0.0),
          (Sprites.medal, const Offset(94, -44), 0.4),
          (Sprites.cobaStamp, const Offset(-80, 40), 0.7),
        ],
      ),
    };
    return Container(
      height: 264,
      width: double.infinity,
      decoration: BoxDecoration(
        color: Color.alphaBlend(bg.withValues(alpha: 0.4), h.card),
        border: Border.all(color: h.line, width: 1.5),
        borderRadius: BorderRadius.circular(20),
      ),
      clipBehavior: Clip.antiAlias,
      child: AnimatedBuilder(
        animation: _t,
        builder: (_, _) => Stack(
          alignment: Alignment.center,
          children: [
            // Lantai kampus di bawah Tri.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 52,
              child: ColoredBox(color: bg.withValues(alpha: 0.4)),
            ),
            for (final (art, at, phase) in items)
              Transform.translate(
                offset: at + Offset(0, _bob(phase)),
                child: PixelSprite(art, pixel: 5),
              ),
            Transform.translate(
              offset: Offset(0, 16 + _bob(0.15) / 2),
              child: PixelSprite(
                widget.art == _Art.stamps ? Sprites.triHappy : Sprites.triIdle,
                pixel: 11,
                semanticLabel: 'Tri, maskot UniTRY',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
