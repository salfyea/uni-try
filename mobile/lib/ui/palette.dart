import 'package:flutter/material.dart';

/// Warna antarmuka. Ada dua set: "Siang" (krem tenang) dan "Malam" (arang kehijauan).
/// Diakses lewat `context.hue`.
@immutable
class Hue extends ThemeExtension<Hue> {
  const Hue({
    required this.paper,
    required this.card,
    required this.sunken,
    required this.line,
    required this.ink,
    required this.muted,
    required this.forest,
    required this.onForest,
    required this.forestSoft,
    required this.berry,
    required this.butter,
    required this.sky,
    required this.lilac,
    required this.coral,
    required this.mint,
  });

  final Color paper;
  final Color card;
  final Color sunken;
  final Color line;
  final Color ink;
  final Color muted;
  final Color forest;
  final Color onForest;
  final Color forestSoft;
  final Color berry;
  final Color butter;
  final Color sky;
  final Color lilac;
  final Color coral;
  final Color mint;

  static const day = Hue(
    paper: Color(0xFFF4F4EF),
    card: Color(0xFFFCFCF9),
    sunken: Color(0xFFE9E9E1),
    line: Color(0xFFD9DAD0),
    ink: Color(0xFF1C211D),
    muted: Color(0xFF5C665E),
    forest: Color(0xFF2F5E4B),
    onForest: Color(0xFFF4FAF6),
    forestSoft: Color(0xFFDDEBE1),
    berry: Color(0xFFE8638F),
    butter: Color(0xFFF6CB57),
    sky: Color(0xFF5FA8E8),
    lilac: Color(0xFFA98BE8),
    coral: Color(0xFFE8705F),
    mint: Color(0xFF7FD6A8),
  );

  static const night = Hue(
    paper: Color(0xFF121714),
    card: Color(0xFF1B241E),
    sunken: Color(0xFF151D18),
    line: Color(0xFF46574A),
    ink: Color(0xFFEEF3EC),
    muted: Color(0xFFB6C5B9),
    forest: Color(0xFF7FD6A8),
    onForest: Color(0xFF121714),
    forestSoft: Color(0xFF253E32),
    berry: Color(0xFFFF8DB0),
    butter: Color(0xFFF6CB57),
    sky: Color(0xFF8BBCC5),
    lilac: Color(0xFFC9B493),
    coral: Color(0xFFFF8A78),
    mint: Color(0xFF7FD6A8),
  );

  static const nightBackdrop = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF1B2A22), Color(0xFF151E18), Color(0xFF121714)],
    stops: [0, 0.58, 1],
  );

  @override
  Hue copyWith() => this;

  @override
  Hue lerp(ThemeExtension<Hue>? other, double t) =>
      t < 0.5 ? this : (other as Hue? ?? this);
}

extension HueContext on BuildContext {
  Hue get hue => Theme.of(this).extension<Hue>() ?? Hue.day;
}

/// Gaya teks: Geist untuk isi, Silkscreen untuk label kecil, Pixelify untuk judul bergaya game.
abstract final class Type {
  static const body = 'Geist';
  static const label = 'Silkscreen';
  static const display = 'Pixelify';

  /// Label huruf kapital kecil, seperti "HARI INI".
  static TextStyle eyebrow(Color color) => TextStyle(
    fontFamily: label,
    fontSize: 11,
    height: 1.2,
    letterSpacing: 0.6,
    color: color,
  );

  static TextStyle pixelTitle(Color color, {double size = 24}) => TextStyle(
    fontFamily: display,
    fontSize: size,
    height: 1.1,
    color: color,
    fontVariations: const [FontVariation.weight(600)],
  );
}
