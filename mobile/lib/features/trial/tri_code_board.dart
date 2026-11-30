import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/trial_lesson.dart';
import '../../ui/confetti.dart';
import '../../ui/palette.dart';
import '../../ui/pixel_art.dart';
import '../../ui/sprites.dart';
import '../../ui/widgets.dart';
import 'tri_code_engine.dart';

const blockLabels = {
  'maju': 'Maju',
  'kiri': 'Belok kiri',
  'kanan': 'Belok kanan',
  'ulangi3': 'Ulangi 3x',
};

const _blockIcons = {
  'maju': Icons.arrow_upward,
  'kiri': Icons.turn_left,
  'kanan': Icons.turn_right,
  'ulangi3': Icons.repeat,
};

/// Papan Tri Code: susun blok, jalankan, lalu lihat Tri berjalan langkah demi langkah dengan blok
/// yang sedang berjalan menyala. Berhasil memberi bintang menurut hematnya blok. [onWin] dipanggil
/// sekali saat animasi menang selesai.
class TriCodeBoard extends StatefulWidget {
  const TriCodeBoard({super.key, required this.step, required this.onWin});
  final BlocksStep step;
  final VoidCallback onWin;

  @override
  State<TriCodeBoard> createState() => _TriCodeBoardState();
}

class _TriCodeBoardState extends State<TriCodeBoard>
    with SingleTickerProviderStateMixin {
  final _program = <String>[];
  TriCodeRun? _run;
  int _frame = 0;
  bool _running = false;
  bool _finished = false;
  int _bumps = 0;
  Timer? _timer;
  late final AnimationController _fx = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  @override
  void dispose() {
    _timer?.cancel();
    _fx.dispose();
    super.dispose();
  }

  TriFrame? get _now {
    final run = _run;
    if (run == null || run.frames.isEmpty) return null;
    return run.frames[_frame.clamp(0, run.frames.length - 1)];
  }

  void _execute() {
    final run = runTriCode(widget.step.grid, _program);
    _timer?.cancel();
    _fx.reset();
    final animate = PixelMotion.of(context);
    setState(() {
      _run = run;
      _frame = animate ? 0 : run.frames.length - 1;
      _running = animate;
      _finished = false;
    });
    if (!animate) {
      _finish();
      return;
    }
    _timer = Timer.periodic(const Duration(milliseconds: 360), (t) {
      if (!mounted) return t.cancel();
      if (_frame >= run.frames.length - 1) {
        t.cancel();
        _finish();
        return;
      }
      setState(() => _frame++);
      if (run.frames[_frame].bump) {
        _bumps++;
        HapticFeedback.lightImpact();
      } else {
        HapticFeedback.selectionClick();
      }
    });
  }

  void _finish() {
    final run = _run!;
    setState(() {
      _running = false;
      _finished = true;
    });
    if (run.won) {
      HapticFeedback.mediumImpact();
      if (PixelMotion.of(context)) {
        _fx.forward(from: 0);
        showConfetti(context);
      }
      widget.onWin();
    } else if (run.frames.isNotEmpty && run.frames.last.bump) {
      _bumps++;
    }
  }

  void _reset() {
    _timer?.cancel();
    _fx.reset();
    setState(() {
      _program.clear();
      _run = null;
      _frame = 0;
      _running = false;
      _finished = false;
    });
  }

  /// Mengubah program saat atau sesudah dijalankan menghapus hasil lama.
  void _edit(VoidCallback change) {
    _timer?.cancel();
    _fx.reset();
    setState(() {
      change();
      _run = null;
      _frame = 0;
      _running = false;
      _finished = false;
    });
  }

  int get _stars {
    final par = widget.step.solution.length;
    final used = _program.length;
    return used <= par
        ? 3
        : used <= par + 1
        ? 2
        : 1;
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    final text = Theme.of(context).textTheme;
    final step = widget.step;
    final run = _run;
    final now = _now;
    final full = _program.length >= step.maxBlocks;
    final won = _finished && (run?.won ?? false);
    // Hanya tabrakan yang menyalahkan satu blok; program yang kurang panjang tidak.
    final failedBlock =
        _finished &&
            run != null &&
            !run.won &&
            (run.frames.lastOrNull?.bump ?? false)
        ? run.frames.last.block
        : null;
    final activeBlock = _running ? now?.block : null;
    final par = step.solution.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Susun blok agar Tri sampai ke bendera (maks ${step.maxBlocks} blok).',
        ),
        const SizedBox(height: 4),
        Text(
          'Muat $par blok? Kamu dapat tiga bintang.',
          style: text.bodySmall?.copyWith(color: h.muted),
        ),
        const SizedBox(height: 12),
        Center(
          child: _Board(
            grid: step.grid,
            frame: now,
            visited: run == null
                ? const {}
                : {for (final f in run.frames.take(_frame + 1)) f.cell},
            won: won,
            bumps: _bumps,
            fx: _fx,
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final b in step.allowed)
              OutlinedButton.icon(
                key: Key('block-$b'),
                onPressed: full || _running
                    ? null
                    : () {
                        HapticFeedback.selectionClick();
                        _edit(() => _program.add(b));
                      },
                icon: Icon(_blockIcons[b] ?? Icons.extension, size: 18),
                label: Text(blockLabels[b] ?? b),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text(
                'Program kamu (ketuk blok untuk menghapus)',
                style: text.labelLarge,
              ),
            ),
            Text(
              '${_program.length}/${step.maxBlocks}',
              key: const Key('tricode-count'),
              style: text.labelLarge?.copyWith(color: full ? h.coral : h.muted),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var i = 0; i < _program.length; i++)
              InputChip(
                key: ValueKey('program-$i'),
                backgroundColor: i == activeBlock
                    ? h.butter
                    : i == failedBlock
                    ? h.coral.withValues(alpha: 0.45)
                    : null,
                label: Text(
                  '${i + 1}. ${blockLabels[_program[i]] ?? _program[i]}',
                ),
                // Tetap aktif saat berjalan supaya blok yang menyala terlihat jelas; ketukan diabaikan.
                onPressed: () {
                  if (!_running) _edit(() => _program.removeAt(i));
                },
              ),
            // Tempat kosong memperlihatkan berapa blok yang masih muat.
            for (var i = _program.length; i < step.maxBlocks; i++)
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: h.line, width: 1.5),
                ),
              ),
          ],
        ),
        if (_program.isEmpty) ...[
          const SizedBox(height: 6),
          Text(
            'Belum ada blok.',
            style: text.bodySmall?.copyWith(color: h.muted),
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            FilledButton.icon(
              key: const Key('tricode-run'),
              onPressed: _program.isEmpty || _running ? null : _execute,
              icon: const Icon(Icons.play_arrow),
              label: Text(_running ? 'Berjalan…' : 'Jalankan'),
            ),
            const SizedBox(width: 8),
            IconButton(
              key: const Key('tricode-undo'),
              tooltip: 'Hapus blok terakhir',
              onPressed: _program.isEmpty || _running
                  ? null
                  : () => _edit(_program.removeLast),
              icon: const Icon(Icons.backspace_outlined),
            ),
            const SizedBox(width: 4),
            TextButton(
              key: const Key('tricode-reset'),
              onPressed: _reset,
              child: const Text('Ulang'),
            ),
          ],
        ),
        if (_finished && run != null) ...[
          const SizedBox(height: 12),
          if (won)
            _WinCard(stars: _stars, used: _program.length, par: par)
          else
            SoftCard(
              color: h.coral.withValues(alpha: 0.14),
              borderColor: h.coral,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PixelSprite(Sprites.triIdle, pixel: 2),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(run.reason!, style: text.titleSmall),
                        const SizedBox(height: 4),
                        Text(
                          failedBlock != null && failedBlock >= 0
                              ? 'Blok ${failedBlock + 1} yang bikin Tri berhenti. Ketuk untuk menggantinya.'
                              : 'Tambahkan blok lagi, lalu jalankan.',
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

/// Kartu kemenangan: judul, tiga bintang, dan komentar tentang hematnya blok.
class _WinCard extends StatelessWidget {
  const _WinCard({required this.stars, required this.used, required this.par});
  final int stars, used, par;

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    final text = Theme.of(context).textTheme;
    final verdict = switch (stars) {
      3 => 'Sempurna! Sehemat solusi Tri, hanya $used blok.',
      2 => 'Hampir sempurna. Satu blok lebih sedikit dapat bintang penuh.',
      _ => 'Berhasil! Coba lagi dengan lebih sedikit blok untuk bintang penuh.',
    };
    return SoftCard(
      key: const Key('tricode-win'),
      color: h.forestSoft,
      borderColor: h.forest,
      child: Row(
        children: [
          PixelSprite(Sprites.triHappy, pixel: 2.5),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tri sampai bendera!', style: text.titleMedium),
                const SizedBox(height: 6),
                Semantics(
                  label: '$stars dari 3 bintang',
                  child: ExcludeSemantics(
                    child: Row(
                      children: [
                        for (var i = 0; i < 3; i++)
                          Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: PixelSprite(
                              Sprites.star,
                              pixel: 3,
                              silhouette: i < stars ? null : h.line,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(verdict, style: text.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Peta bergaya pixel: lantai berpetak, batu sebagai dinding, bendera yang menyala saat menang,
/// dan Tri yang bergerak mulus dari petak ke petak.
class _Board extends StatelessWidget {
  const _Board({
    required this.grid,
    required this.frame,
    required this.visited,
    required this.won,
    required this.bumps,
    required this.fx,
  });

  final List<String> grid;
  final TriFrame? frame;
  final Set<Cell> visited;
  final bool won;
  final int bumps;
  final Animation<double> fx;

  Cell _find(String ch) {
    for (var r = 0; r < grid.length; r++) {
      final c = grid[r].indexOf(ch);
      if (c >= 0) return (r, c);
    }
    return (0, 0);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    final rows = grid.length;
    final cols = grid.map((r) => r.length).reduce(math.max);
    return LayoutBuilder(
      builder: (context, box) {
        final cell = math.min(84.0, (box.maxWidth - 12) / cols);
        final tri = frame ?? TriFrame(_find('S'), 0, -1);
        final flag = _find('F');
        final motion = PixelMotion.of(context);
        final spritePx = cell * 0.78 / 16;
        final spriteSize = spritePx * 16;
        Offset at(Cell c) => Offset(
          c.$2 * cell + (cell - spriteSize) / 2,
          c.$1 * cell + (cell - spriteSize) / 2,
        );
        final triAt = at(tri.cell);
        final flagAt = Offset(
          flag.$2 * cell + cell * 0.22,
          flag.$1 * cell + cell * 0.1,
        );
        return Semantics(
          label:
              'Peta Tri Code $rows baris. Tri ada di baris ${tri.cell.$1 + 1}, kolom ${tri.cell.$2 + 1}.',
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: h.card,
              border: Border.all(color: h.line, width: 1.5),
              borderRadius: BorderRadius.circular(14),
            ),
            child: SizedBox(
              width: cell * cols,
              height: cell * rows,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: ExcludeSemantics(
                      child: CustomPaint(
                        painter: _TilePainter(
                          grid: grid,
                          visited: visited,
                          flag: flag,
                          start: _find('S'),
                          won: won,
                          hue: h,
                        ),
                      ),
                    ),
                  ),
                  AnimatedPositioned(
                    duration: motion
                        ? const Duration(milliseconds: 300)
                        : Duration.zero,
                    curve: Curves.easeInOut,
                    left: flagAt.dx,
                    top: flagAt.dy - (won ? cell * 0.12 : 0),
                    child: AnimatedScale(
                      scale: won ? 1.25 : 1,
                      duration: motion
                          ? const Duration(milliseconds: 300)
                          : Duration.zero,
                      child: PixelSprite(Sprites.flag, pixel: cell * 0.6 / 12),
                    ),
                  ),
                  AnimatedPositioned(
                    duration: motion
                        ? const Duration(milliseconds: 300)
                        : Duration.zero,
                    curve: Curves.easeInOut,
                    left: triAt.dx,
                    top: triAt.dy,
                    child: AnimatedBuilder(
                      animation: fx,
                      builder: (_, child) {
                        final t = fx.value;
                        // Lompat gembira tiga kali saat menang.
                        final hop = won && t > 0
                            ? -math.sin(t * math.pi * 3).abs() *
                                  cell *
                                  0.3 *
                                  (1 - t)
                            : 0.0;
                        return Transform.translate(
                          offset: Offset(0, hop),
                          child: child,
                        );
                      },
                      child: _Shake(
                        trigger: bumps,
                        child: Transform.flip(
                          flipX: tri.heading == 2,
                          child: PixelSprite(
                            won ? Sprites.triHappy : Sprites.triIdle,
                            pixel: spritePx,
                            semanticLabel: 'Tri',
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Panah kecil menunjukkan Tri menghadap ke mana.
                  AnimatedPositioned(
                    duration: motion
                        ? const Duration(milliseconds: 300)
                        : Duration.zero,
                    left:
                        triAt.dx +
                        spriteSize / 2 -
                        7 +
                        _arrow(tri.heading).dx * (spriteSize * 0.62),
                    top:
                        triAt.dy +
                        spriteSize / 2 -
                        7 +
                        _arrow(tri.heading).dy * (spriteSize * 0.62),
                    child: IgnorePointer(
                      child: Transform.rotate(
                        angle: tri.heading * math.pi / 2,
                        child: Icon(
                          Icons.play_arrow,
                          size: 14,
                          color: h.butter,
                          shadows: [Shadow(color: h.ink, blurRadius: 2)],
                        ),
                      ),
                    ),
                  ),
                  if (won)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: AnimatedBuilder(
                          animation: fx,
                          builder: (_, _) => CustomPaint(
                            painter: _SparklePainter(
                              t: fx.value,
                              center: Offset(
                                flag.$2 * cell + cell / 2,
                                flag.$1 * cell + cell / 2,
                              ),
                              size: cell,
                              colors: [h.butter, h.berry, h.mint, h.sky],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static Offset _arrow(int heading) => switch (heading) {
    0 => const Offset(1, 0),
    1 => const Offset(0, 1),
    2 => const Offset(-1, 0),
    _ => const Offset(0, -1),
  };
}

/// Getar singkat ke kiri dan kanan setiap kali [trigger] bertambah, seperti Tri terbentur.
class _Shake extends StatelessWidget {
  const _Shake({required this.trigger, required this.child});
  final int trigger;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (trigger == 0 || !PixelMotion.of(context)) return child;
    return TweenAnimationBuilder<double>(
      key: ValueKey(trigger),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 380),
      builder: (_, t, child) => Transform.translate(
        offset: Offset(math.sin(t * math.pi * 6) * 5 * (1 - t), 0),
        child: child,
      ),
      child: child,
    );
  }
}

class _TilePainter extends CustomPainter {
  _TilePainter({
    required this.grid,
    required this.visited,
    required this.flag,
    required this.start,
    required this.won,
    required this.hue,
  });

  final List<String> grid;
  final Set<Cell> visited;
  final Cell flag, start;
  final bool won;
  final Hue hue;

  @override
  void paint(Canvas canvas, Size size) {
    final rows = grid.length;
    final cols = grid.map((r) => r.length).reduce(math.max);
    final cell = size.width / cols;
    final px = cell / 8; // petak dibagi 8x8 piksel
    final light = Color.alphaBlend(
      hue.mint.withValues(alpha: 0.16),
      hue.sunken,
    );
    final dark = Color.alphaBlend(hue.mint.withValues(alpha: 0.28), hue.sunken);
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < grid[r].length; c++) {
        final x = c * cell, y = r * cell;
        final ch = grid[r][c];
        if (ch == '#') {
          // Batu: tubuh gelap dengan sorot terang di kiri atas dan bayangan di kanan bawah.
          pixelRect(canvas, hue.ink, x, y, cell, cell);
          pixelRect(canvas, hue.muted, x + px, y + px, cell - 3 * px, px);
          pixelRect(canvas, hue.muted, x + px, y + px, px, cell - 3 * px);
          pixelRect(
            canvas,
            Colors.black.withValues(alpha: 0.35),
            x + px,
            y + cell - 2 * px,
            cell - 2 * px,
            px,
          );
          pixelRect(
            canvas,
            Colors.black.withValues(alpha: 0.35),
            x + cell - 2 * px,
            y + px,
            px,
            cell - 2 * px,
          );
          continue;
        }
        pixelRect(canvas, (r + c).isEven ? light : dark, x, y, cell, cell);
        // Rumput kecil agar lantai tidak datar.
        final seed = r * 7 + c * 13;
        if (seed % 3 != 0) {
          pixelRect(
            canvas,
            hue.forest.withValues(alpha: 0.35),
            x + px * (1 + seed % 5),
            y + px * (2 + seed % 4),
            px,
            px,
          );
        }
        if (seed % 4 == 1) {
          pixelRect(
            canvas,
            hue.forest.withValues(alpha: 0.28),
            x + px * (5 - seed % 3),
            y + px * (6 - seed % 2),
            px,
            px,
          );
        }
        if (visited.contains((r, c)) && (r, c) != flag) {
          // Jejak kaki Tri.
          pixelRect(
            canvas,
            hue.butter.withValues(alpha: 0.85),
            x + px * 2,
            y + px * 5,
            px,
            px,
          );
          pixelRect(
            canvas,
            hue.butter.withValues(alpha: 0.85),
            x + px * 5,
            y + px * 2,
            px,
            px,
          );
        }
      }
    }
    // Petak awal diberi penanda emas di keempat sudutnya.
    final sx = start.$2 * cell, sy = start.$1 * cell;
    for (final corner in [(0.0, 0.0), (1.0, 0.0), (0.0, 1.0), (1.0, 1.0)]) {
      pixelRect(
        canvas,
        hue.butter,
        sx + corner.$1 * (cell - 2 * px),
        sy + corner.$2 * (cell - px),
        2 * px,
        px,
      );
      pixelRect(
        canvas,
        hue.butter,
        sx + corner.$1 * (cell - px),
        sy + corner.$2 * (cell - 2 * px),
        px,
        2 * px,
      );
    }
    // Petak bendera berkilau hijau, dan makin terang saat menang.
    final fx = flag.$2 * cell, fy = flag.$1 * cell;
    pixelRect(
      canvas,
      hue.mint.withValues(alpha: won ? 0.75 : 0.4),
      fx,
      fy,
      cell,
      cell,
    );
    pixelRect(canvas, hue.forest, fx, fy, cell, px * 0.6);
    pixelRect(canvas, hue.forest, fx, fy + cell - px * 0.6, cell, px * 0.6);
    pixelRect(canvas, hue.forest, fx, fy, px * 0.6, cell);
    pixelRect(canvas, hue.forest, fx + cell - px * 0.6, fy, px * 0.6, cell);
  }

  @override
  bool shouldRepaint(_TilePainter old) =>
      old.visited.length != visited.length ||
      old.won != won ||
      old.grid != grid ||
      old.hue != hue;
}

/// Percikan warna-warni yang menyebar dari bendera, lalu memudar.
class _SparklePainter extends CustomPainter {
  _SparklePainter({
    required this.t,
    required this.center,
    required this.size,
    required this.colors,
  });

  final double t;
  final Offset center;
  final double size;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size canvasSize) {
    if (t <= 0 || t >= 1) return;
    const count = 14;
    for (var i = 0; i < count; i++) {
      final angle = i / count * math.pi * 2 + (i.isEven ? 0.2 : 0);
      final dist =
          size *
          (0.4 + 1.5 * Curves.easeOut.transform(t)) *
          (i % 3 == 0 ? 1.25 : 1);
      final p = center + Offset(math.cos(angle), math.sin(angle)) * dist;
      final s = size * (i.isEven ? 0.13 : 0.09) * (1 - t * 0.6);
      pixelRect(
        canvas,
        colors[i % colors.length].withValues(alpha: (1 - t).clamp(0, 1)),
        (p.dx - s / 2).roundToDouble(),
        (p.dy - s / 2).roundToDouble(),
        s,
        s,
      );
    }
  }

  @override
  bool shouldRepaint(_SparklePainter old) => old.t != t;
}
