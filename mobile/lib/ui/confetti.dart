import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'pixel_art.dart';

const _colors = [
  Color(0xFFE8638F),
  Color(0xFFF6CB57),
  Color(0xFF7FD6A8),
  Color(0xFF5FA8E8),
  Color(0xFFA98BE8),
  Color(0xFFFFFFFF),
];

/// Hujan konfeti kotak-kotak selama sekitar satu setengah detik.
/// Tidak berbuat apa-apa bila animasi dimatikan.
void showConfetti(BuildContext context) {
  if (!PixelMotion.of(context)) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late final OverlayEntry entry;
  entry = OverlayEntry(builder: (_) => _Confetti(onDone: () => entry.remove()));
  overlay.insert(entry);
}

class _Piece {
  _Piece(math.Random r)
    : x = 0.15 + r.nextDouble() * 0.7,
      y = -0.05 - r.nextDouble() * 0.15,
      vx = (r.nextDouble() - 0.5) * 0.012,
      vy = 0.012 + r.nextDouble() * 0.014,
      size = 4.0 + r.nextInt(3) * 2,
      color = _colors[r.nextInt(_colors.length)];

  double x, y;
  final double vx, vy, size;
  final Color color;
}

class _Confetti extends StatefulWidget {
  const _Confetti({required this.onDone});
  final VoidCallback onDone;

  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<_Confetti> {
  final _pieces = List.generate(42, (_) => _Piece(math.Random()));
  Timer? _timer;
  int _ticks = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted) return;
      setState(() {
        _ticks++;
        for (final p in _pieces) {
          p.x += p.vx;
          p.y += p.vy;
        }
      });
      if (_ticks >= 34) {
        _timer?.cancel();
        widget.onDone();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, box) => Stack(
          children: [
            for (final p in _pieces)
              Positioned(
                left: (p.x * box.maxWidth / 4).roundToDouble() * 4,
                top: (p.y * box.maxHeight / 4).roundToDouble() * 4,
                child: Container(width: p.size, height: p.size, color: p.color),
              ),
          ],
        ),
      ),
    ),
  );
}
