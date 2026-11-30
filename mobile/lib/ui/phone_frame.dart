import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'palette.dart';

/// Di layar lebar (peramban desktop atau tablet) aplikasi tampil sebagai satu kolom selebar
/// ponsel di tengah, supaya susunannya sama dengan di HP dan tidak melebar jadi jarang-jarang.
/// Di ponsel dan di aplikasi biasa widget ini tidak mengubah apa pun.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({
    super.key,
    required this.child,
    bool? enabled,
    this.width = 430,
    this.breakpoint = 560,
  }) : enabled = enabled ?? kIsWeb;

  final Widget child;
  final bool enabled;

  /// Lebar kolom ponsel pada layar lebar.
  final double width;

  /// Layar selebar ini atau lebih sempit dibiarkan penuh.
  final double breakpoint;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    final media = MediaQuery.of(context);
    if (media.size.width <= breakpoint) return child;
    final hue = context.hue;
    // Tinggi kolom dibatasi seperti ponsel, jadi di monitor lebar kolomnya tetap proporsional.
    final tall = media.size.height > 1000 ? 960.0 : media.size.height;
    final framed = media.size.height > 1000;
    final inner = MediaQuery(
      data: media.copyWith(size: Size(width, tall)),
      child: ClipRect(child: child),
    );
    return NightBackdrop(
      child: ColoredBox(
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.transparent
            : hue.sunken,
        child: Center(
          child: Container(
            key: const Key('phone-frame'),
            width: width,
            height: tall,
            decoration: BoxDecoration(
              color: hue.paper,
              borderRadius: BorderRadius.circular(framed ? 28 : 0),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 32,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(framed ? 28 : 0),
              border: Border.symmetric(
                vertical: BorderSide(color: hue.line, width: 2),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: inner,
          ),
        ),
      ),
    );
  }
}

/// Latar mode malam dengan titik piksel kecil yang tidak ikut bergulir.
class NightBackdrop extends StatelessWidget {
  const NightBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (Theme.of(context).brightness != Brightness.dark) return child;
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: Hue.nightBackdrop),
      child: CustomPaint(painter: const _BackdropPixels(), child: child),
    );
  }
}

class _BackdropPixels extends CustomPainter {
  const _BackdropPixels();

  @override
  void paint(Canvas canvas, Size size) {
    const spacing = 12.0;
    final pixels = Path();
    for (var y = spacing / 2; y < size.height; y += spacing) {
      final offset = (y ~/ spacing).isEven ? spacing / 2 : spacing;
      for (var x = offset; x < size.width; x += spacing) {
        pixels.addRect(Rect.fromLTWH(x, y, 2, 2));
      }
    }
    canvas.drawPath(pixels, Paint()..color = const Color(0x1CBCD4C0));
  }

  @override
  bool shouldRepaint(_BackdropPixels oldDelegate) => false;
}
