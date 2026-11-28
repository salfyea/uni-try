import 'package:flutter/material.dart';

import 'pixel_art.dart';

enum HairStyle { short, long, bun, curly }

enum Accessory { none, glasses, headphones, beanie, ribbon }

const _skins = [
  (Color(0xFFF6D2B0), Color(0xFFE2B58E)),
  (Color(0xFFE5B48A), Color(0xFFC99467)),
  (Color(0xFFC08A5E), Color(0xFFA0704A)),
  (Color(0xFF8A5A3C), Color(0xFF6E4429)),
];
const _hairs = [
  (Color(0xFF2B2330), Color(0xFF1A141F)),
  (Color(0xFF6B4226), Color(0xFF4F2F1A)),
  (Color(0xFFD9A441), Color(0xFFB88624)),
  (Color(0xFFE8638F), Color(0xFFC24A74)),
  (Color(0xFF8B6BE0), Color(0xFF6C4FC0)),
  (Color(0xFF5FA8E8), Color(0xFF428AC8)),
];
const _shirts = [
  (Color(0xFF2F5E4B), Color(0xFF1F4436)),
  (Color(0xFFE8638F), Color(0xFFC24A74)),
  (Color(0xFF5FA8E8), Color(0xFF428AC8)),
  (Color(0xFFF6CB57), Color(0xFFD6A93A)),
  (Color(0xFFA98BE8), Color(0xFF8468C8)),
  (Color(0xFFE8705F), Color(0xFFC4523F)),
];

/// Jumlah pilihan tiap bagian, dipakai pembuat karakter dan tes.
abstract final class AvatarChoices {
  static int get skins => _skins.length;
  static int get hairColors => _hairs.length;
  static int get shirts => _shirts.length;
  static Color skin(int i) => _skins[i % _skins.length].$1;
  static Color hair(int i) => _hairs[i % _hairs.length].$1;
  static Color shirt(int i) => _shirts[i % _shirts.length].$1;
}

/// Susunan karakter yang dipilih pengguna. Disimpan sebagai teks pendek.
@immutable
class AvatarSpec {
  const AvatarSpec({
    this.skin = 0,
    this.hair = HairStyle.short,
    this.hairColor = 0,
    this.shirt = 0,
    this.accessory = Accessory.none,
  });

  final int skin;
  final HairStyle hair;
  final int hairColor;
  final int shirt;
  final Accessory accessory;

  /// Karakter acak yang selalu sama untuk [seed] yang sama.
  factory AvatarSpec.fromSeed(int seed) {
    int pick(int n, int salt) =>
        ((seed * 2654435761 + salt * 40503) >> 3).abs() % n;
    return AvatarSpec(
      skin: pick(_skins.length, 1),
      hair: HairStyle.values[pick(HairStyle.values.length, 2)],
      hairColor: pick(_hairs.length, 3),
      shirt: pick(_shirts.length, 4),
      accessory: Accessory.values[pick(Accessory.values.length, 5)],
    );
  }

  AvatarSpec copyWith({
    int? skin,
    HairStyle? hair,
    int? hairColor,
    int? shirt,
    Accessory? accessory,
  }) => AvatarSpec(
    skin: skin ?? this.skin,
    hair: hair ?? this.hair,
    hairColor: hairColor ?? this.hairColor,
    shirt: shirt ?? this.shirt,
    accessory: accessory ?? this.accessory,
  );

  /// Bentuk "1.0.3.2.0" (kulit.rambut.warnaRambut.baju.aksesori).
  String encode() =>
      [skin, hair.index, hairColor, shirt, accessory.index].join('.');

  /// Teks yang rusak atau di luar jangkauan menghasilkan karakter bawaan.
  static AvatarSpec decode(String? raw) {
    final p = raw?.split('.').map(int.tryParse).toList();
    if (p == null || p.length != 5 || p.contains(null)) {
      return const AvatarSpec();
    }
    bool ok(int v, int n) => v >= 0 && v < n;
    if (!ok(p[0]!, _skins.length) ||
        !ok(p[1]!, HairStyle.values.length) ||
        !ok(p[2]!, _hairs.length) ||
        !ok(p[3]!, _shirts.length) ||
        !ok(p[4]!, Accessory.values.length)) {
      return const AvatarSpec();
    }
    return AvatarSpec(
      skin: p[0]!,
      hair: HairStyle.values[p[1]!],
      hairColor: p[2]!,
      shirt: p[3]!,
      accessory: Accessory.values[p[4]!],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AvatarSpec && other.encode() == encode();

  @override
  int get hashCode => encode().hashCode;
}

// Huruf khusus avatar: a/A kulit, j/J rambut, u/U baju, x aksesori.
const _base = '''
............
............
...kkkkkk...
..kaaaaaak..
..kaaaaaak..
..kakaakak..
..kpaaaapk..
..kaakkaak..
...kaaaak...
....kaak....
.kuuuaauuuk.
kuuuuuuuuuuk
kuuuuUuuuuuk
kkkkkkkkkkkk
''';

const _hair = {
  HairStyle.short: '''
............
...kkkkkk...
..kjjjjjjk..
..kjjjjjjk..
..kjaaaajk..
............
............
............
............
............
............
............
............
............
''',
  HairStyle.long: '''
............
...kkkkkk...
..kjjjjjjk..
..kjjjjjjk..
..kjaaaajk..
..kj....jk..
..kj....jk..
..kj....jk..
..kjJ..Jjk..
..kjj..jjk..
............
............
............
............
''',
  HairStyle.bun: '''
....kkkk....
...kjjjjk...
..kkjjjjkk..
..kjjjjjjk..
..kjaaaajk..
............
............
............
............
............
............
............
............
............
''',
  HairStyle.curly: '''
..kkkkkkkk..
.kjjjjjjjjk.
kjjjJjjJjjjk
kjjjjjjjjjjk
kjjaaaaaajjk
.kj......jk.
............
............
............
............
............
............
............
............
''',
};

const _accessory = {
  Accessory.none: null,
  Accessory.glasses: '''
............
............
............
............
............
..kxxkkxxk..
............
............
............
............
............
............
............
............
''',
  Accessory.headphones: '''
............
...xxxxxx...
..x......x..
.xx......xx.
.xx......xx.
.xx......xx.
.xx......xx.
............
............
............
............
............
............
............
''',
  Accessory.beanie: '''
............
...xxxxxx...
..xxxxxxxx..
.kxxxxxxxxk.
.kkkkkkkkkk.
............
............
............
............
............
............
............
............
............
''',
  Accessory.ribbon: '''
............
............
..xx....xx..
.xxxx..xxxx.
..xx....xx..
............
............
............
............
............
............
............
............
............
''',
};

String _compose(List<String?> layers) {
  final grids = [
    for (final l in layers)
      if (l != null)
        [
          for (final r in l.split('\n'))
            if (r.trim().isNotEmpty) r.trim(),
        ],
  ];
  final out = <String>[];
  for (var y = 0; y < grids.first.length; y++) {
    final row = StringBuffer();
    for (var x = 0; x < grids.first[y].length; x++) {
      var ch = '.';
      for (final g in grids) {
        final c = g[y][x];
        if (c != '.') ch = c;
      }
      row.write(ch);
    }
    out.add(row.toString());
  }
  return out.join('\n');
}

final _cache = <AvatarSpec, PixelArt>{};

/// Gambar pixel 12x14 untuk satu karakter.
PixelArt avatarArt(AvatarSpec spec) => _cache.putIfAbsent(spec, () {
  final s = _skins[spec.skin % _skins.length];
  final h = _hairs[spec.hairColor % _hairs.length];
  final t = _shirts[spec.shirt % _shirts.length];
  final accessoryColor = switch (spec.accessory) {
    Accessory.glasses => const Color(0xFF1C211D),
    Accessory.headphones => const Color(0xFF47524A),
    Accessory.beanie => const Color(0xFFE8705F),
    _ => const Color(0xFFF6CB57),
  };
  return PixelArt(
    _compose([_base, _hair[spec.hair], _accessory[spec.accessory]]),
    keepOutline: true,
    palette: {
      'a': s.$1,
      'A': s.$2,
      'j': h.$1,
      'J': h.$2,
      'u': t.$1,
      'U': t.$2,
      'x': accessoryColor,
    },
  );
});

/// Karakter pengguna atau peserta.
class PixelAvatar extends StatelessWidget {
  const PixelAvatar(this.spec, {super.key, this.pixel = 4, this.semanticLabel});

  final AvatarSpec spec;
  final double pixel;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) =>
      PixelSprite(avatarArt(spec), pixel: pixel, semanticLabel: semanticLabel);
}
