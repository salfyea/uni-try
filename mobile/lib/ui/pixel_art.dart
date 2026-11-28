import 'package:flutter/material.dart';

/// Satu huruf = satu warna. '.' berarti transparan.
const Map<String, Color> pixelPalette = {
  'k': Color(0xFF1C211D),
  'K': Color(0xFF47524A),
  'w': Color(0xFFFFFFFF),
  'W': Color(0xFFF4F4EF),
  'c': Color(0xFFFFF0D6),
  'C': Color(0xFFF0D2A4),
  'p': Color(0xFFFF9EBD),
  'P': Color(0xFFE8638F),
  'r': Color(0xFFE8705F),
  'R': Color(0xFFB84A3E),
  'o': Color(0xFFF29A4A),
  'y': Color(0xFFF9D56E),
  'Y': Color(0xFFE0A526),
  'l': Color(0xFFB5E36B),
  'g': Color(0xFF5FBF7F),
  'G': Color(0xFF2F8F5B),
  'F': Color(0xFF1F5E43),
  'b': Color(0xFF8FD0FF),
  'B': Color(0xFF4C9BE8),
  'N': Color(0xFF1B2A6B),
  'n': Color(0xFF0A1030),
  'v': Color(0xFFC7B0FF),
  'V': Color(0xFF8B6BE0),
  'm': Color(0xFFB07A4F),
  'M': Color(0xFF7A4B2B),
  's': Color(0xFFC9C7D6),
  'S': Color(0xFF8A879E),
  'e': Color(0xFFFFF4B0),
};

/// Gambar pixel dari teks. Semua baris harus sama panjang.
class PixelArt {
  PixelArt(String source, {this.palette = const {}, this.keepOutline = false})
    : rows = [
        for (final line in source.split('\n'))
          if (line.trim().isNotEmpty) line.trim(),
      ];

  final List<String> rows;

  /// Warna tambahan atau penimpa untuk huruf tertentu (dipakai avatar).
  final Map<String, Color> palette;

  /// Maskot dan karakter mempertahankan garis luar gelapnya di tema malam; ikon tidak.
  final bool keepOutline;

  Color? colorOf(String ch) => palette[ch] ?? pixelPalette[ch];

  int get width => rows.first.length;
  int get height => rows.length;

  /// Jalur per warna dalam satuan piksel sprite; dihitung sekali lalu disimpan.
  late final Map<Color, Path> paths = _buildPaths();

  Map<Color, Path> _buildPaths() {
    final out = <Color, Path>{};
    for (var y = 0; y < rows.length; y++) {
      final row = rows[y];
      for (var x = 0; x < row.length; x++) {
        final color = colorOf(row[x]);
        if (color == null) continue;
        out
            .putIfAbsent(color, Path.new)
            .addRect(Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1));
      }
    }
    return out;
  }

  /// Baris yang tidak sama panjang, atau huruf yang tidak ada di palet.
  List<String> problems() => [
    for (var y = 0; y < rows.length; y++) ...[
      if (rows[y].length != width)
        'baris $y: panjang ${rows[y].length}, seharusnya $width',
      for (final ch in rows[y].split(''))
        if (ch != '.' && colorOf(ch) == null)
          'baris $y: huruf "$ch" tidak dikenal',
    ],
  ];
}

class _SpritePainter extends CustomPainter {
  _SpritePainter(
    this.layers,
    this.pixel,
    this.silhouette,
    this.flip,
    this.outline,
  );

  final List<PixelArt> layers;
  final double pixel;
  final Color? silhouette;
  final bool flip;

  /// Pengganti warna garis luar 'k' (dipakai di tema malam supaya ikon tetap terlihat).
  final Color? outline;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    if (flip) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    canvas.scale(pixel);
    for (final art in layers) {
      for (final e in art.paths.entries) {
        canvas.drawPath(
          e.value,
          Paint()
            ..color =
                silhouette ??
                (!art.keepOutline &&
                        outline != null &&
                        e.key == pixelPalette['k']
                    ? outline!
                    : e.key)
            ..isAntiAlias = false,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SpritePainter old) =>
      old.pixel != pixel ||
      old.silhouette != silhouette ||
      old.flip != flip ||
      old.outline != outline ||
      old.layers.length != layers.length ||
      !_same(old.layers, layers);

  static bool _same(List<PixelArt> a, List<PixelArt> b) {
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }
}

/// Menampilkan [PixelArt] dengan kelipatan piksel tetap supaya tetap tajam.
class PixelSprite extends StatelessWidget {
  const PixelSprite(
    this.art, {
    super.key,
    this.pixel = 3,
    this.overlays = const [],
    this.silhouette,
    this.flip = false,
    this.semanticLabel,
  });

  final PixelArt art;
  final double pixel;
  final List<PixelArt> overlays;

  /// Jika diisi, sprite digambar satu warna ini saja (untuk yang masih terkunci).
  final Color? silhouette;
  final bool flip;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final sprite = RepaintBoundary(
      child: CustomPaint(
        size: Size(art.width * pixel, art.height * pixel),
        painter: _SpritePainter(
          [art, ...overlays],
          pixel,
          silhouette,
          flip,
          Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFFD9E0FF)
              : null,
        ),
      ),
    );
    if (semanticLabel == null) return ExcludeSemantics(child: sprite);
    return Semantics(
      label: semanticLabel,
      image: true,
      child: ExcludeSemantics(child: sprite),
    );
  }
}

/// Animasi bergerak boleh dimatikan oleh pengguna (aksesibilitas) atau oleh tes.
abstract final class PixelMotion {
  /// Tes mematikan ini agar `pumpAndSettle` tidak menunggu animasi tanpa akhir.
  static bool enabled = true;

  static bool of(BuildContext context) =>
      enabled && !MediaQuery.disableAnimationsOf(context);
}

/// Dipakai painter latar yang menggambar ke kanvas piksel rendah.
void pixelRect(
  Canvas canvas,
  Color color,
  double x,
  double y,
  double w,
  double h,
) {
  canvas.drawRect(
    Rect.fromLTWH(x, y, w, h),
    Paint()
      ..color = color
      ..isAntiAlias = false,
  );
}
