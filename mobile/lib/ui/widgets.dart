import 'dart:async';

import 'package:flutter/material.dart';

import 'avatar.dart';
import 'palette.dart';
import 'pixel_art.dart';
import 'sprites.dart';

/// Label kecil huruf kapital bergaya pixel, seperti "HARI INI".
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  // Silkscreen hanya punya huruf kapital, jadi teks asli tidak perlu diubah.
  // Tanda "&" di Silkscreen terbaca seperti "$", jadi ditulis "dan"; pembaca layar tetap membaca teks asli.
  Widget build(BuildContext context) => Text(
    text.replaceAll(' & ', ' dan '),
    semanticsLabel: text,
    style: Type.eyebrow(color ?? context.hue.muted),
  );
}

/// Kartu tenang dengan garis tipis. Dapat ditekan bila [onTap] diisi.
class SoftCard extends StatelessWidget {
  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    return Material(
      color: color ?? h.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor ?? h.line, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : InkWell(
              onTap: onTap,
              child: Padding(padding: padding, child: child),
            ),
    );
  }
}

/// Judul bagian: label kecil di atas, judul besar, dan aksi opsional di kanan.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.eyebrow,
    this.title,
    this.action,
  });
  final String eyebrow;
  final String? title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Eyebrow(eyebrow),
            if (title != null) ...[
              const SizedBox(height: 4),
              Semantics(
                header: true,
                child: Text(
                  title!,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ],
          ],
        ),
      ),
      ?action,
    ],
  );
}

/// Bilah kemajuan berpetak, seperti bilah nyawa di game.
class PixelBar extends StatelessWidget {
  const PixelBar({
    super.key,
    required this.value,
    this.color,
    this.segments = 12,
    this.height = 14,
  });

  /// 0 sampai 1.
  final double value;
  final Color? color;
  final int segments;
  final double height;

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    return Semantics(
      value: '${(value * 100).round()} persen',
      child: ExcludeSemantics(
        child: CustomPaint(
          size: Size.fromHeight(height),
          painter: _BarPainter(
            value.clamp(0, 1).toDouble(),
            color ?? h.forest,
            h.sunken,
            h.line,
            segments,
          ),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter(this.value, this.fill, this.empty, this.line, this.segments);
  final double value;
  final Color fill, empty, line;
  final int segments;

  @override
  void paint(Canvas canvas, Size size) {
    pixelRect(canvas, line, 0, 0, size.width, size.height);
    pixelRect(canvas, empty, 2, 2, size.width - 4, size.height - 4);
    final inner = size.width - 8;
    final gap = 2.0;
    final w = (inner - gap * (segments - 1)) / segments;
    final lit = (value * segments).ceil();
    for (var i = 0; i < segments; i++) {
      if (i >= lit) break;
      pixelRect(canvas, fill, 4 + i * (w + gap), 4, w, size.height - 8);
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.value != value ||
      old.fill != fill ||
      old.empty != empty ||
      old.line != line;
}

/// Gelembung ucapan dengan ekor kecil di kiri bawah.
class SpeechBubble extends StatelessWidget {
  const SpeechBubble({super.key, required this.child, this.tailLeft = 22});
  final Widget child;
  final double tailLeft;

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SoftCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: child,
        ),
        Padding(
          padding: EdgeInsets.only(left: tailLeft),
          child: CustomPaint(
            size: const Size(14, 7),
            painter: _TailPainter(h.card, h.line),
          ),
        ),
      ],
    );
  }
}

class _TailPainter extends CustomPainter {
  _TailPainter(this.fill, this.line);
  final Color fill, line;

  @override
  void paint(Canvas canvas, Size size) {
    pixelRect(canvas, line, 0, 0, 14, 1.5);
    pixelRect(canvas, fill, 1, 0, 12, 1.5);
    pixelRect(canvas, line, 1, 0, 2, 3);
    pixelRect(canvas, fill, 3, 0, 8, 3);
    pixelRect(canvas, line, 11, 0, 2, 3);
    pixelRect(canvas, line, 3, 3, 2, 2);
    pixelRect(canvas, fill, 5, 3, 4, 2);
    pixelRect(canvas, line, 9, 3, 2, 2);
    pixelRect(canvas, line, 5, 5, 4, 2);
  }

  @override
  bool shouldRepaint(_TailPainter old) => old.fill != fill || old.line != line;
}

/// Pil kecil berisi ikon pixel dan teks, misalnya status "Sesi mulai 2 jam lagi".
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    this.art,
    this.dot,
    this.onTap,
  });
  final String label;
  final PixelArt? art;

  /// Titik berwarna di depan teks, seperti penanda "live".
  final Color? dot;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    return Material(
      color: h.card.withValues(alpha: 0.94),
      shape: StadiumBorder(side: BorderSide(color: h.line, width: 1.5)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dot != null) ...[
                Container(width: 8, height: 8, color: dot),
                const SizedBox(width: 8),
              ],
              if (art != null) ...[
                PixelSprite(art!, pixel: 2),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: Type.body,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: h.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kotak besar di Beranda: ikon pixel, label kecil, dan judul.
class BentoTile extends StatelessWidget {
  const BentoTile({
    super.key,
    required this.art,
    required this.eyebrow,
    required this.title,
    required this.onTap,
    this.tint,
  });
  final PixelArt art;
  final String eyebrow;
  final String title;
  final VoidCallback onTap;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: (tint ?? h.forestSoft),
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: PixelSprite(art, pixel: 3),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Eyebrow(eyebrow),
                const SizedBox(height: 3),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Indikator memuat: Tri melompat-lompat.
class PixelLoader extends StatefulWidget {
  const PixelLoader({super.key, this.label = 'Memuat…'});
  final String label;

  @override
  State<PixelLoader> createState() => _PixelLoaderState();
}

class _PixelLoaderState extends State<PixelLoader> {
  Timer? _timer;
  int _tick = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timer?.cancel();
    _timer = PixelMotion.of(context)
        ? Timer.periodic(const Duration(milliseconds: 220), (_) {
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
    final up = _tick % 4 == 1 || _tick % 4 == 2;
    return Semantics(
      label: widget.label,
      liveRegion: true,
      child: ExcludeSemantics(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 64,
                child: Align(
                  alignment: up ? Alignment.topCenter : Alignment.bottomCenter,
                  child: PixelSprite(
                    _tick % 9 == 8 ? Sprites.triBlink : Sprites.triIdle,
                    pixel: 2,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Eyebrow(widget.label + '.' * (_tick % 3 + 1)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Deretan avatar kecil yang saling tumpang, misalnya "6 orang ikut".
class AvatarStack extends StatelessWidget {
  const AvatarStack({
    super.key,
    required this.people,
    this.extra = 0,
    this.pixel = 2,
  });
  final List<AvatarSpec> people;

  /// Jumlah orang di luar yang tergambar.
  final int extra;
  final double pixel;

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    final size = 12 * pixel;
    return SizedBox(
      height: 14 * pixel,
      width: people.isEmpty
          ? 0
          : size +
                (people.length - 1) * size * 0.6 +
                (extra > 0 ? size * 0.9 : 0),
      child: Stack(
        children: [
          for (var i = 0; i < people.length; i++)
            Positioned(
              left: i * size * 0.6,
              child: PixelAvatar(people[i], pixel: pixel),
            ),
          if (extra > 0)
            Positioned(
              left: people.length * size * 0.6,
              top: 3 * pixel,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: h.forestSoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('+$extra', style: Type.eyebrow(h.forest)),
              ),
            ),
        ],
      ),
    );
  }
}
