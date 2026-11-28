import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/features/avatar/avatar_controller.dart';
import 'package:unitry/features/home/outfit.dart';
import 'package:unitry/ui/avatar.dart';
import 'package:unitry/ui/pixel_art.dart';
import 'package:unitry/ui/scene.dart';
import 'package:unitry/ui/sprites.dart';
import 'package:unitry/ui/theme.dart';
import 'package:unitry/ui/widgets.dart';

void main() {
  group('sprite', () {
    test('semua baris sama panjang dan hanya memakai huruf palet', () {
      for (final e in Sprites.all.entries) {
        expect(e.value.problems(), isEmpty, reason: e.key);
      }
    });

    test('ikon berukuran 12x12 dan maskot 16x16', () {
      for (final e in Sprites.all.entries) {
        final mascot = e.key.startsWith('tri') || e.key.startsWith('acc');
        expect(e.value.width, mascot ? 16 : 12, reason: e.key);
        expect(e.value.height, mascot ? 16 : 12, reason: e.key);
      }
    });

    test('semua kombinasi avatar menghasilkan gambar 12x14 yang valid', () {
      for (final hair in HairStyle.values) {
        for (final acc in Accessory.values) {
          final art = avatarArt(
            AvatarSpec(
              hair: hair,
              accessory: acc,
              skin: 2,
              hairColor: 3,
              shirt: 4,
            ),
          );
          expect(art.problems(), isEmpty, reason: '$hair $acc');
          expect((art.width, art.height), (12, 14));
        }
      }
    });
  });

  group('avatar', () {
    test('disimpan dan dibaca kembali apa adanya', () {
      const spec = AvatarSpec(
        skin: 3,
        hair: HairStyle.curly,
        hairColor: 5,
        shirt: 2,
        accessory: Accessory.beanie,
      );
      expect(AvatarSpec.decode(spec.encode()), spec);
    });

    test('teks rusak atau di luar jangkauan jatuh ke karakter bawaan', () {
      for (final bad in [
        null,
        '',
        'abc',
        '1.2.3',
        '9.0.0.0.0',
        '0.9.0.0.0',
        '0.0.0.0.9',
        '-1.0.0.0.0',
        '0.0.0.0.0.0',
      ]) {
        expect(AvatarSpec.decode(bad), const AvatarSpec(), reason: '$bad');
      }
    });

    test('karakter dari seed selalu sama dan selalu valid', () {
      for (var seed = -5; seed < 200; seed++) {
        final spec = AvatarSpec.fromSeed(seed);
        expect(spec, AvatarSpec.fromSeed(seed));
        expect(AvatarSpec.decode(spec.encode()), spec, reason: 'seed $seed');
      }
    });

    test(
      'controller memuat, menyimpan, dan tidak gagal bila penyimpanan rusak',
      () async {
        final store = MemoryAvatarStore();
        final c = AvatarController(store);
        await c.load();
        expect(c.spec, const AvatarSpec());
        await c.save(const AvatarSpec(skin: 1, hair: HairStyle.bun));
        expect(
          AvatarSpec.decode(await store.read()),
          const AvatarSpec(skin: 1, hair: HairStyle.bun),
        );

        final broken = AvatarController(_BrokenStore());
        await broken.load();
        await broken.save(const AvatarSpec(skin: 2));
        expect(broken.spec.skin, 2);
      },
    );
  });

  group('tampilan', () {
    test('pakaian Tri bertambah menurut level', () {
      expect(triOutfit(1), isEmpty);
      expect(triOutfit(2), [Sprites.accScarf]);
      expect(triOutfit(3), [Sprites.accScarf, Sprites.accHat]);
      expect(triOutfit(5), [Sprites.accScarf, Sprites.accHat]);
      expect(triOutfit(6), [Sprites.accScarf, Sprites.accCrown]);
    });

    test('suasana mengikuti jam', () {
      expect(SceneMood.fromHour(2), SceneMood.night);
      expect(SceneMood.fromHour(5.5), SceneMood.dusk);
      expect(SceneMood.fromHour(12), SceneMood.day);
      expect(SceneMood.fromHour(17), SceneMood.dusk);
      expect(SceneMood.fromHour(18.5), SceneMood.night);
      expect(SceneMood.fromHour(23.9), SceneMood.night);
    });

    testWidgets(
      'adegan, bilah, dan avatar tergambar di tema terang dan gelap',
      (tester) async {
        for (final brightness in Brightness.values) {
          await tester.pumpWidget(
            MaterialApp(
              theme: buildTheme(brightness),
              home: Scaffold(
                body: ListView(
                  children: [
                    CampusScene(
                      mood: SceneMood.night,
                      paper: Colors.white,
                      people: [const AvatarSpec()],
                      mascotOverlays: triOutfit(6),
                    ),
                    const PixelBar(value: 0.5),
                    const PixelBar(value: 7),
                    const PixelBar(value: -3),
                    const PixelLoader(),
                    AvatarStack(
                      people: [
                        for (var i = 0; i < 3; i++) AvatarSpec.fromSeed(i),
                      ],
                      extra: 4,
                    ),
                  ],
                ),
              ),
            ),
          );
          expect(tester.takeException(), isNull, reason: '$brightness');
        }
      },
    );

    testWidgets('animasi dimatikan oleh pengaturan aksesibilitas', (
      tester,
    ) async {
      PixelMotion.enabled = true;
      addTearDown(() => PixelMotion.enabled = false);
      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: Scaffold(body: PixelLoader()),
          ),
        ),
      );
      // Tidak ada pewaktu berulang, jadi pumpAndSettle selesai.
      await tester.pumpAndSettle();
    });
  });
}

class _BrokenStore implements AvatarStore {
  @override
  Future<String?> read() async => throw StateError('rusak');

  @override
  Future<void> write(String value) async => throw StateError('rusak');
}
