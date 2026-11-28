import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Bingkai dengan sudut bertingkat ala pixel art. Dipakai untuk stempel, lencana,
/// dan kartu bergaya game. Bayangan keras (tanpa blur) digambar di luar bingkai.
class PixelBorder extends OutlinedBorder {
  const PixelBorder({
    this.step = 4,
    super.side = const BorderSide(width: 2),
    this.shadow = 0,
    this.shadowColor = const Color(0x33000000),
  });

  /// Ukuran tiap anak tangga di sudut, dalam piksel layar.
  final double step;

  /// Jarak bayangan keras ke kanan-bawah; 0 berarti tanpa bayangan.
  final double shadow;
  final Color shadowColor;

  Path _shape(Rect rect) {
    final s = math.max(
      0.0,
      math.min(step, math.min(rect.width, rect.height) / 3),
    );
    final l = rect.left, t = rect.top, r = rect.right, b = rect.bottom;
    return Path()..addPolygon([
      Offset(l + s, t),
      Offset(r - s, t),
      Offset(r - s, t + s),
      Offset(r, t + s),
      Offset(r, b - s),
      Offset(r - s, b - s),
      Offset(r - s, b),
      Offset(l + s, b),
      Offset(l + s, b - s),
      Offset(l, b - s),
      Offset(l, t + s),
      Offset(l + s, t + s),
    ], true);
  }

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.width);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      _shape(rect.deflate(side.width));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _shape(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (shadow > 0) {
      final main = _shape(rect);
      final offset = main.shift(Offset(shadow, shadow));
      canvas.drawPath(
        Path.combine(PathOperation.difference, offset, main),
        Paint()
          ..color = shadowColor
          ..isAntiAlias = false,
      );
    }
    if (side.style == BorderStyle.none || side.width <= 0) return;
    canvas.drawPath(
      _shape(rect.deflate(side.width / 2)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = side.width
        ..strokeJoin = StrokeJoin.miter
        ..color = side.color
        ..isAntiAlias = false,
    );
  }

  @override
  PixelBorder copyWith({
    BorderSide? side,
    double? step,
    double? shadow,
    Color? shadowColor,
  }) => PixelBorder(
    step: step ?? this.step,
    side: side ?? this.side,
    shadow: shadow ?? this.shadow,
    shadowColor: shadowColor ?? this.shadowColor,
  );

  @override
  ShapeBorder scale(double t) => PixelBorder(
    step: step * t,
    side: side.scale(t),
    shadow: shadow * t,
    shadowColor: shadowColor,
  );
}
