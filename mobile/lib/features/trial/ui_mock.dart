import 'package:flutter/material.dart';

/// Contoh layar aplikasi untuk kelas UI/UX, digambar dari kode (tanpa file gambar).
class UiMock extends StatelessWidget {
  const UiMock(this.kind, {super.key});

  /// `clean`, `cluttered`, `low_contrast`, atau `high_contrast`.
  final String kind;

  static const _labels = {
    'clean': 'Contoh layar rapi dengan satu tombol utama',
    'cluttered': 'Contoh layar penuh tombol dan teks',
    'low_contrast': 'Contoh teks abu-abu tipis di latar terang',
    'high_contrast': 'Contoh teks gelap tegas di latar terang',
  };

  @override
  Widget build(BuildContext context) {
    Widget bar(double w, Color c, [double h = 8]) => Container(
      width: w,
      height: h,
      margin: const EdgeInsets.only(bottom: 6),
      color: c,
    );
    const ink = Color(0xFF1C211D);
    final body = switch (kind) {
      'cluttered' => [
        for (var i = 0; i < 4; i++)
          Row(
            children: [
              bar(36, const Color(0xFFE8705F), 14),
              const SizedBox(width: 4),
              bar(36, const Color(0xFF4C9BE8), 14),
            ],
          ),
        bar(70, ink),
        bar(60, ink),
      ],
      'low_contrast' => [
        bar(80, const Color(0xFFDADAD4)),
        bar(70, const Color(0xFFDADAD4)),
        bar(76, const Color(0xFFDADAD4)),
      ],
      'high_contrast' => [bar(80, ink), bar(70, ink), bar(76, ink)],
      _ => [
        bar(70, ink),
        bar(50, const Color(0xFF8A879E)),
        const SizedBox(height: 16),
        bar(80, const Color(0xFF2F8F5B), 18),
      ],
    };
    return Semantics(
      label: _labels[kind] ?? 'Contoh layar',
      image: true,
      child: ExcludeSemantics(
        child: Container(
          width: 100,
          height: 150,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFFF4F4EF),
            border: Border.all(color: ink, width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: body,
          ),
        ),
      ),
    );
  }
}
