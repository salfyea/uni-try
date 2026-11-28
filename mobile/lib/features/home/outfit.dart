import '../../ui/pixel_art.dart';
import '../../ui/sprites.dart';

/// Pakaian Tri bertambah seiring level: syal, topi toga, lalu mahkota.
List<PixelArt> triOutfit(int level) => [
  if (level >= 2) Sprites.accScarf,
  if (level >= 3 && level < 6) Sprites.accHat,
  if (level >= 6) Sprites.accCrown,
];
