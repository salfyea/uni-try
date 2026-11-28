import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'avatar.dart';
import 'pixel_art.dart';
import 'sprites.dart';

/// Suasana adegan menurut jam di WIB.
enum SceneMood {
  day,
  dusk,
  night;

  static SceneMood fromHour(double hour) {
    if (hour < 5) return night;
    if (hour < 6) return dusk;
    if (hour < 16.5) return day;
    if (hour < 18.5) return dusk;
    return night;
  }

  String get label => switch (this) {
    day => 'Siang di kampus',
    dusk => 'Senja di kampus',
    night => 'Malam di kampus',
  };
}

const _w = 180;
const _h = 108;

class _Look {
  const _Look({
    required this.sky,
    required this.hill,
    required this.building,
    required this.roof,
    required this.column,
    required this.lit,
    required this.grass,
    required this.grassLight,
    required this.grassDark,
    required this.leafDark,
    required this.leafMid,
    required this.leafLight,
    required this.path,
    required this.wire,
  });

  final List<Color> sky;
  final Color hill, building, roof, column, lit, grass, grassLight, grassDark;
  final Color leafDark, leafMid, leafLight, path, wire;

  static const day = _Look(
    sky: [
      Color(0xFF55AEF0),
      Color(0xFF6EBBF4),
      Color(0xFF88C8F7),
      Color(0xFFA1D5F9),
      Color(0xFFBDE2FA),
      Color(0xFFD8EFFB),
    ],
    hill: Color(0xFF8DBF9A),
    building: Color(0xFFE9DCC4),
    roof: Color(0xFFB8644F),
    column: Color(0xFFFFF6E4),
    lit: Color(0xFFBFD9E8),
    grass: Color(0xFF58B063),
    grassLight: Color(0xFF6CC574),
    grassDark: Color(0xFF3F9453),
    leafDark: Color(0xFF2E7D45),
    leafMid: Color(0xFF3F9A55),
    leafLight: Color(0xFF6CC574),
    path: Color(0xFFE6D3A8),
    wire: Color(0xFF47524A),
  );

  static const dusk = _Look(
    sky: [
      Color(0xFF2E2A6E),
      Color(0xFF5A3B86),
      Color(0xFF8F4A92),
      Color(0xFFC75C8E),
      Color(0xFFF0805F),
      Color(0xFFFFB26B),
    ],
    hill: Color(0xFF4A4C86),
    building: Color(0xFF7A5C86),
    roof: Color(0xFF3C2C5C),
    column: Color(0xFFC9A6C0),
    lit: Color(0xFFFFE08A),
    grass: Color(0xFF2F7A5C),
    grassLight: Color(0xFF3C9068),
    grassDark: Color(0xFF235E4B),
    leafDark: Color(0xFF1C5440),
    leafMid: Color(0xFF28705A),
    leafLight: Color(0xFF3C9068),
    path: Color(0xFFB59A92),
    wire: Color(0xFF2B2140),
  );

  static const night = _Look(
    sky: [
      Color(0xFF090E2C),
      Color(0xFF0E1846),
      Color(0xFF142459),
      Color(0xFF1A306B),
      Color(0xFF233F80),
      Color(0xFF2C4D92),
    ],
    hill: Color(0xFF14224F),
    building: Color(0xFF1B2A5E),
    roof: Color(0xFF0E1740),
    column: Color(0xFF2E3F7A),
    lit: Color(0xFFFFE08A),
    grass: Color(0xFF1C4C3F),
    grassLight: Color(0xFF265E4B),
    grassDark: Color(0xFF133A31),
    leafDark: Color(0xFF0F3B30),
    leafMid: Color(0xFF17503F),
    leafLight: Color(0xFF226150),
    path: Color(0xFF4A5A7A),
    wire: Color(0xFF0A1030),
  );

  static _Look of(SceneMood m) => switch (m) {
    SceneMood.day => day,
    SceneMood.dusk => dusk,
    SceneMood.night => night,
  };
}

void _r(Canvas c, Color color, num x, num y, num w, num h) =>
    pixelRect(c, color, x.toDouble(), y.toDouble(), w.toDouble(), h.toDouble());

void _blob(Canvas c, Color color, int cx, int cy, int r) {
  for (var dy = -r; dy <= r; dy++) {
    final half = math.sqrt(r * r - dy * dy).floor();
    _r(c, color, cx - half, cy + dy, 2 * half + 1, 1);
  }
}

void _art(Canvas c, PixelArt art, double x, double y) {
  c.save();
  c.translate(x, y);
  for (final e in art.paths.entries) {
    c.drawPath(
      e.value,
      Paint()
        ..color = e.key
        ..isAntiAlias = false,
    );
  }
  c.restore();
}

// Huruf 3x5 untuk papan "UNITRY".
const _glyphs = {
  'U': ['x.x', 'x.x', 'x.x', 'x.x', 'xxx'],
  'N': ['xxx', 'x.x', 'x.x', 'x.x', 'x.x'],
  'I': ['xxx', '.x.', '.x.', '.x.', 'xxx'],
  'T': ['xxx', '.x.', '.x.', '.x.', '.x.'],
  'R': ['xx.', 'x.x', 'xx.', 'x.x', 'x.x'],
  'Y': ['x.x', 'x.x', '.x.', '.x.', '.x.'],
};

// Posisi tetap supaya tampilan stabil dan mudah ditandai.
const _seats = <(double, double)>[
  (108, 73),
  (94, 74),
  (122, 74),
  (80, 85),
  (128, 85),
];

class _StaticPainter extends CustomPainter {
  _StaticPainter(this.mood, this.paper, this.people);

  final SceneMood mood;
  final Color paper;
  final List<AvatarSpec> people;

  @override
  void paint(Canvas canvas, Size size) {
    final look = _Look.of(mood);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / _w, size.height / _h);
    final rng = math.Random(7);

    // Langit berlapis dengan tepi berbintik.
    for (var i = 0; i < look.sky.length; i++) {
      _r(canvas, look.sky[i], 0, i * 12, _w, 12);
      if (i + 1 < look.sky.length) {
        for (var x = 0; x < _w; x += 2) {
          _r(canvas, look.sky[i + 1], x + (i % 2), i * 12 + 11, 1, 1);
          _r(canvas, look.sky[i], x + ((i + 1) % 2), (i + 1) * 12, 1, 1);
        }
      }
    }

    // Matahari atau bulan, dan bintang.
    switch (mood) {
      case SceneMood.day:
        _blob(canvas, const Color(0xFFFFF1A8), 138, 20, 8);
        _blob(canvas, const Color(0xFFFFD84D), 138, 20, 6);
      case SceneMood.dusk:
        _blob(canvas, const Color(0xFFFFC27A), 118, 62, 9);
        _blob(canvas, const Color(0xFFFFE08A), 118, 62, 6);
      case SceneMood.night:
        _blob(canvas, const Color(0xFFF4F1D8), 140, 20, 7);
        _blob(canvas, look.sky[0], 143, 17, 6);
        for (var i = 0; i < 38; i++) {
          final x = rng.nextInt(_w), y = rng.nextInt(46);
          _r(
            canvas,
            i % 7 == 0 ? const Color(0xFFFFF4B0) : const Color(0xFFC9D6FF),
            x,
            y,
            1,
            1,
          );
          if (i % 9 == 0) {
            _r(canvas, const Color(0xFFFFFFFF), x - 1, y, 3, 1);
            _r(canvas, const Color(0xFFFFFFFF), x, y - 1, 1, 3);
          }
        }
    }

    // Bukit jauh dan kota kecil.
    for (var x = 0; x < _w; x++) {
      final top =
          60 + (math.sin(x * 0.045) * 5 + math.sin(x * 0.12) * 2).round();
      _r(canvas, look.hill, x, top, 1, 76 - top);
    }
    var bx = 74;
    while (bx < 140) {
      final bw = 7 + rng.nextInt(7), bh = 10 + rng.nextInt(16);
      _r(canvas, look.building, bx, 72 - bh, bw, bh);
      for (var wy = 72 - bh + 2; wy < 70; wy += 4) {
        for (var wx = bx + 1; wx < bx + bw - 1; wx += 3) {
          if (mood != SceneMood.day && rng.nextInt(10) < 6) {
            _r(canvas, look.lit, wx, wy, 1, 2);
          }
        }
      }
      bx += bw + 2;
    }

    // Papan "UNITRY" vertikal.
    _r(canvas, const Color(0xFF1C211D), 3, 28, 8, 42);
    _r(canvas, const Color(0xFF47524A), 3, 28, 8, 1);
    var gy = 30;
    for (final ch in 'UNITRY'.split('')) {
      final g = _glyphs[ch]!;
      for (var yy = 0; yy < 5; yy++) {
        for (var xx = 0; xx < 3; xx++) {
          if (g[yy][xx] == 'x') {
            _r(canvas, const Color(0xFFFFF4D0), 5 + xx, gy + yy, 1, 1);
          }
        }
      }
      gy += 6;
    }

    // Aula dengan tiang, atap segitiga, dan menara jam.
    const hx = 14, hy = 52;
    _r(canvas, look.building, hx, hy, 46, 22);
    for (var i = 0; i < 9; i++) {
      _r(canvas, look.roof, hx - 2 + i, 44 + (8 - i), 50 - i * 2, 1);
    }
    _r(canvas, look.roof, hx - 3, 51, 52, 2);
    for (var i = 0; i < 6; i++) {
      _r(canvas, look.column, hx + 3 + i * 7, hy + 2, 3, 20);
    }
    _r(canvas, look.roof, 31, 62, 12, 12);
    _r(
      canvas,
      mood == SceneMood.day ? const Color(0xFF47524A) : look.lit,
      33,
      64,
      8,
      10,
    );
    _r(canvas, look.building, hx + 46, 30, 10, 44);
    _r(canvas, look.roof, hx + 45, 28, 12, 3);
    _r(canvas, look.roof, hx + 47, 24, 8, 4);
    _r(canvas, look.roof, hx + 49, 21, 4, 3);
    _r(canvas, const Color(0xFFFFF6E4), hx + 48, 34, 6, 6);
    _r(canvas, const Color(0xFF1C211D), hx + 50, 35, 1, 3);
    _r(canvas, const Color(0xFF1C211D), hx + 50, 37, 2, 1);
    for (var wy = 44; wy < 70; wy += 6) {
      _r(
        canvas,
        mood == SceneMood.day ? look.lit : look.lit,
        hx + 49,
        wy,
        2,
        3,
      );
    }

    // Tanah, bintik rumput, dan jalan setapak.
    _r(canvas, look.grass, 0, 74, _w, _h - 74);
    for (var i = 0; i < 520; i++) {
      final x = rng.nextInt(_w), y = 74 + rng.nextInt(_h - 74);
      _r(canvas, i.isEven ? look.grassLight : look.grassDark, x, y, 1, 1);
      if (i % 5 == 0) _r(canvas, look.grassLight, x, y - 1, 1, 2);
    }
    for (var i = 0; i < 14; i++) {
      final t = i / 13;
      final px = 22 + t * 70 + math.sin(t * 5) * 6;
      final py = 100 - t * 12;
      _r(canvas, look.path, px, py, 6 - t * 2, 3);
      _r(canvas, look.grassDark, px + 1, py + 3, 5 - t * 2, 1);
    }

    // Semak.
    for (final b in const [
      (2, 82, 6),
      (30, 80, 5),
      (68, 80, 6),
      (160, 90, 7),
      (172, 84, 6),
    ]) {
      _blob(canvas, look.leafDark, b.$1, b.$2, b.$3);
      _blob(canvas, look.leafMid, b.$1 - 1, b.$2 - 1, b.$3 - 2);
      _r(canvas, look.leafLight, b.$1 - 2, b.$2 - 3, 2, 1);
    }

    // Pohon besar di kanan.
    _r(canvas, const Color(0xFF6B4226), 146, 52, 9, 42);
    _r(canvas, const Color(0xFF8A5A3C), 146, 52, 3, 42);
    _r(canvas, const Color(0xFF4F2F1A), 153, 52, 2, 42);
    _r(canvas, const Color(0xFF4F2F1A), 141, 92, 19, 3);
    for (final c in const [
      (150, 40, 22),
      (132, 50, 15),
      (170, 46, 15),
      (152, 22, 15),
      (138, 30, 11),
      (166, 28, 11),
    ]) {
      _blob(canvas, look.leafDark, c.$1, c.$2, c.$3);
    }
    for (final c in const [
      (148, 37, 19),
      (130, 47, 12),
      (167, 43, 12),
      (150, 19, 12),
      (136, 28, 8),
      (164, 26, 8),
    ]) {
      _blob(canvas, look.leafMid, c.$1, c.$2, c.$3);
    }
    for (final c in const [
      (141, 29, 8),
      (152, 15, 6),
      (128, 43, 5),
      (160, 32, 5),
    ]) {
      _blob(canvas, look.leafLight, c.$1, c.$2, c.$3);
    }
    for (var i = 0; i < 90; i++) {
      final a = rng.nextDouble() * 6.283, d = rng.nextDouble() * 26;
      final x = (150 + math.cos(a) * d).round(),
          y = (34 + math.sin(a) * d * 0.9).round();
      _r(canvas, i.isEven ? look.leafLight : look.leafDark, x, y, 2, 1);
    }

    // Lampu hias dari tiang ke pohon.
    _r(canvas, const Color(0xFF47524A), 76, 54, 2, 40);
    _r(canvas, const Color(0xFF47524A), 74, 54, 6, 2);
    for (var x = 77; x <= 146; x++) {
      final t = (x - 77) / 69;
      _r(canvas, look.wire, x, 58 + math.sin(t * math.pi) * 7, 1, 1);
    }

    // Kayu duduk dan orang-orangnya.
    final seats = [
      for (var i = 0; i < _seats.length; i++)
        (_seats[i], i < people.length ? people[i] : AvatarSpec.fromSeed(i + 3)),
    ];
    for (final s in seats) {
      _art(canvas, avatarArt(s.$2), s.$1.$1, s.$1.$2);
    }
    const wood = Color(0xFF8A5A3C), woodDark = Color(0xFF6B4226);
    for (final log in const [
      (88.0, 85.0, 48.0),
      (74.0, 96.0, 24.0),
      (124.0, 96.0, 24.0),
    ]) {
      _r(canvas, wood, log.$1, log.$2, log.$3, 4);
      _r(canvas, woodDark, log.$1, log.$2 + 3, log.$3, 1);
      _r(canvas, const Color(0xFFC08A5E), log.$1, log.$2, 2, 4);
    }
    for (var i = 0; i < 9; i++) {
      final a = i / 9 * 6.283;
      _r(
        canvas,
        const Color(0xFF8A879E),
        112 + math.cos(a) * 9,
        95 + math.sin(a) * 3.5,
        2,
        2,
      );
    }
    _r(canvas, const Color(0xFF47524A), 110, 93, 6, 2);

    // Tepi bawah bergerigi menyatu dengan halaman.
    for (var x = 0; x < _w; x++) {
      final jag = 1 + ((x * 7919) % 11) ~/ 4;
      _r(canvas, paper, x, _h - jag, 1, jag);
      if (x % 2 == 0) _r(canvas, paper, x, _h - jag - 2, 1, 1);
      if (x % 3 == 0) _r(canvas, paper, x + 1, _h - jag - 1, 1, 1);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StaticPainter old) =>
      old.mood != mood ||
      old.paper != paper ||
      !_samePeople(old.people, people);

  static bool _samePeople(List<AvatarSpec> a, List<AvatarSpec> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Lapisan bergerak: awan, kerlip bintang dan lampu, kunang-kunang, api, penanda "kamu".
class _LivePainter extends CustomPainter {
  _LivePainter(this.mood, this.tick);

  final SceneMood mood;
  final int tick;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / _w, size.height / _h);

    if (mood != SceneMood.night) {
      final cloud = mood == SceneMood.day
          ? const Color(0xFFFFFFFF)
          : const Color(0xFFFFD9C2);
      final shade = mood == SceneMood.day
          ? const Color(0xFFDCEBF7)
          : const Color(0xFFE9A9B0);
      for (final c in const [
        (10.0, 14.0, 0.35),
        (70.0, 28.0, 0.22),
        (118.0, 8.0, 0.3),
      ]) {
        final x = (c.$1 + tick * c.$3) % (_w + 40) - 20;
        _r(canvas, shade, x + 2, c.$2 + 5, 20, 1);
        _r(canvas, cloud, x, c.$2 + 3, 24, 3);
        _r(canvas, cloud, x + 4, c.$2 + 1, 12, 2);
        _r(canvas, cloud, x + 8, c.$2 - 1, 6, 2);
      }
    } else {
      final rng = math.Random(11);
      for (var i = 0; i < 6; i++) {
        final x = rng.nextInt(_w), y = rng.nextInt(44);
        if ((tick + i * 3) % 12 < 6) {
          _r(canvas, const Color(0xFFFFFFFF), x, y, 1, 1);
        }
      }
      for (var i = 0; i < 9; i++) {
        final bx = 60 + i * 10 + math.sin((tick + i * 5) * 0.2) * 5;
        final by = 76 + math.cos((tick + i * 7) * 0.17) * 8 + (i % 3) * 6;
        _r(
          canvas,
          (tick + i) % 6 < 4
              ? const Color(0xFFF4FF8A)
              : const Color(0xFF7A9A4A),
          bx,
          by,
          1,
          1,
        );
      }
    }

    // Lampu hias berkedip bergantian.
    const colors = [
      Color(0xFFF9D56E),
      Color(0xFFFF9EBD),
      Color(0xFF7FD6A8),
      Color(0xFF8FD0FF),
    ];
    for (var i = 0; i < 10; i++) {
      final x = 80 + i * 7.0;
      final t = (x - 77) / 69;
      final on = mood != SceneMood.day || i.isEven;
      final bright = (tick + i) % 4 < 3;
      _r(
        canvas,
        bright && on ? colors[i % 4] : colors[i % 4].withValues(alpha: 0.55),
        x,
        59 + math.sin(t * math.pi) * 7,
        2,
        2,
      );
    }

    // Api unggun.
    final f = tick % 3;
    if (mood != SceneMood.day) {
      for (var i = 0; i < 4; i++) {
        _r(
          canvas,
          const Color(0xFFFFB347).withValues(alpha: 0.12),
          100 + i,
          88 + i,
          28 - i * 2,
          14 - i * 2,
        );
      }
    }
    _r(canvas, const Color(0xFFE8705F), 110, 89 + (f == 1 ? 1 : 0), 8, 5);
    _r(canvas, const Color(0xFFF29A4A), 111, 87 + (f == 2 ? 1 : 0), 6, 7);
    _r(canvas, const Color(0xFFF9D56E), 112, 85 + f % 2, 4, 8);
    _r(canvas, const Color(0xFFFFF4B0), 113, 89 - f % 2, 2, 4);
    if (tick % 4 < 2) {
      _r(
        canvas,
        const Color(0xFFFFF4B0),
        109 + (tick % 5),
        83 - (tick % 3),
        1,
        1,
      );
    }

    // Penanda di atas karakter pengguna.
    final bob = tick % 6 < 3 ? 0 : 1;
    _r(canvas, const Color(0xFFF9D56E), 111 - 3, 63 + bob, 7, 1);
    _r(canvas, const Color(0xFFF9D56E), 111 - 2, 64 + bob, 5, 1);
    _r(canvas, const Color(0xFFF9D56E), 111 - 1, 65 + bob, 3, 1);
    _r(canvas, const Color(0xFFF9D56E), 111, 66 + bob, 1, 1);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LivePainter old) => old.tick != tick || old.mood != mood;
}

/// Adegan kampus pixel art. [people] pertama adalah karakter pengguna.
class CampusScene extends StatefulWidget {
  const CampusScene({
    super.key,
    required this.mood,
    required this.paper,
    required this.people,
    this.overlay,
    this.mascotOverlays = const [],
  });

  final SceneMood mood;

  /// Warna latar halaman, supaya tepi bawah menyatu.
  final Color paper;
  final List<AvatarSpec> people;
  final Widget? overlay;

  /// Pakaian Tri (syal, topi, mahkota) yang ditumpuk di atas maskot.
  final List<PixelArt> mascotOverlays;

  @override
  State<CampusScene> createState() => _CampusSceneState();
}

class _CampusSceneState extends State<CampusScene> {
  Timer? _timer;
  int _tick = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timer?.cancel();
    _timer = PixelMotion.of(context)
        ? Timer.periodic(const Duration(milliseconds: 160), (_) {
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
  Widget build(BuildContext context) => Semantics(
    label: 'Ilustrasi kampus pada ${widget.mood.label.toLowerCase()}',
    image: true,
    child: AspectRatio(
      aspectRatio: _w / _h,
      child: LayoutBuilder(
        builder: (context, box) {
          final scale = box.maxWidth / _w;
          final mascot = _tick % 14 == 13 ? Sprites.triBlink : Sprites.triIdle;
          return Stack(
            fit: StackFit.expand,
            children: [
              ExcludeSemantics(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _StaticPainter(
                      widget.mood,
                      widget.paper,
                      widget.people,
                    ),
                  ),
                ),
              ),
              ExcludeSemantics(
                child: CustomPaint(painter: _LivePainter(widget.mood, _tick)),
              ),
              Positioned(
                left: 40 * scale,
                top: (78 + (_tick % 8 < 4 ? 0 : 1)) * scale,
                child: PixelSprite(
                  mascot,
                  pixel: scale * 1.5,
                  overlays: widget.mascotOverlays,
                ),
              ),
              ?widget.overlay,
            ],
          );
        },
      ),
    ),
  );
}
