import 'package:flutter/material.dart';

import '../../core/storage/local_store.dart';
import '../../ui/palette.dart';
import '../../ui/pixel_art.dart';
import '../../ui/sprites.dart';
import '../../ui/widgets.dart';

/// Ingat apakah perangkat ini sudah melihat tur singkat di Beranda. Bisa diulang dari Profil.
class AppTourGate extends ChangeNotifier {
  AppTourGate(this._local, {required this._pending});

  static const storageKey = 'app_tour_seen';

  final LocalStore _local;
  bool _pending;

  static Future<AppTourGate> load(LocalStore local) async {
    String? seen;
    try {
      seen = await local.read(storageKey);
    } catch (_) {
      // Penyimpanan rusak tidak boleh menahan aplikasi.
    }
    return AppTourGate(local, pending: seen == null);
  }

  /// Benar selama tur belum selesai atau dilewati.
  bool get pending => _pending;

  Future<void> dismiss() async {
    if (!_pending) return;
    _pending = false;
    notifyListeners();
    try {
      await _local.write(storageKey, '1');
    } catch (_) {
      // Gagal menyimpan hanya berarti tur tampil lagi di peluncuran berikutnya.
    }
  }

  /// Dipakai tombol "Ulangi tur singkat" di Profil.
  void restart() {
    if (_pending) return;
    _pending = true;
    notifyListeners();
    try {
      _local.remove(storageKey);
    } catch (_) {}
  }
}

/// Satu langkah tur: tab mana yang disorot dan apa yang dikatakan Tri.
class TourStep {
  const TourStep(this.tab, this.title, this.text);
  final int tab;
  final String title, text;
}

const tourSteps = [
  TourStep(
    0,
    'Beranda',
    'Ini pusatmu. Level, kelas singkat, dan jalan pintas ke semua fitur ada di sini.',
  ),
  TourStep(
    1,
    'Jelajah',
    'Cari kegiatan dan unit yang cocok. Ada rekomendasi dari Tri Quest juga.',
  ),
  TourStep(
    2,
    'Jadwal',
    'Sesi yang sudah kamu booking muncul di sini, lengkap dengan tiket QR untuk check-in.',
  ),
  TourStep(
    3,
    'Passport',
    'Setiap sesi yang kamu hadiri jadi stempel. Kumpulkan dan lihat mana yang paling pas.',
  ),
  TourStep(
    4,
    'Profil',
    'Atur minat, tema, dan avatar. Tur ini bisa diulang dari sini kapan saja.',
  ),
];

/// Lapisan gelap dengan lubang di atas tab yang dijelaskan, ditambah kartu dari Tri.
class AppTourOverlay extends StatefulWidget {
  const AppTourOverlay({
    super.key,
    required this.tabKeys,
    required this.onDone,
  });

  /// Satu kunci per tab, berurutan sama dengan [TourStep.tab].
  final List<GlobalKey> tabKeys;
  final VoidCallback onDone;

  @override
  State<AppTourOverlay> createState() => _AppTourOverlayState();
}

class _AppTourOverlayState extends State<AppTourOverlay> {
  int _i = 0;
  Rect? _hole;

  @override
  void initState() {
    super.initState();
    _measureSoon();
  }

  void _measureSoon() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    final mine = context.findRenderObject();
    final target = widget.tabKeys[tourSteps[_i].tab].currentContext
        ?.findRenderObject();
    if (mine is! RenderBox || target is! RenderBox || !target.attached) return;
    final origin = mine.globalToLocal(target.localToGlobal(Offset.zero));
    setState(() => _hole = origin & target.size);
  });

  void _go(int to) {
    setState(() => _i = to);
    _measureSoon();
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    final step = tourSteps[_i];
    final last = _i == tourSteps.length - 1;
    return LayoutBuilder(
      builder: (context, box) {
        final hole = _hole;
        return Stack(
          children: [
            // Menyerap ketukan supaya halaman di bawahnya tidak ikut bereaksi.
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {},
                child: CustomPaint(painter: _SpotPainter(hole, h.butter)),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: hole == null ? 100 : box.maxHeight - hole.top + 18,
              child: Semantics(
                container: true,
                label:
                    'Tur singkat, langkah ${_i + 1} dari ${tourSteps.length}',
                child: SoftCard(
                  key: const Key('tour-card'),
                  borderColor: h.butter,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          PixelSprite(Sprites.triHappy, pixel: 2),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Eyebrow(
                              'Langkah ${_i + 1} dari ${tourSteps.length}',
                            ),
                          ),
                          TextButton(
                            key: const Key('tour-skip'),
                            onPressed: widget.onDone,
                            child: const Text('Lewati'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        step.title,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        step.text,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          const Spacer(),
                          if (_i > 0)
                            TextButton(
                              key: const Key('tour-back'),
                              onPressed: () => _go(_i - 1),
                              child: const Text('Kembali'),
                            ),
                          FilledButton(
                            key: const Key('tour-next'),
                            onPressed: last ? widget.onDone : () => _go(_i + 1),
                            child: Text(last ? 'Selesai' : 'Lanjut'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SpotPainter extends CustomPainter {
  _SpotPainter(this.hole, this.ring);
  final Rect? hole;
  final Color ring;

  @override
  void paint(Canvas canvas, Size size) {
    final dim = Paint()..color = const Color(0xB3060A12);
    final full = Path()..addRect(Offset.zero & size);
    final h = hole;
    if (h == null) {
      canvas.drawPath(full, dim);
      return;
    }
    final spot = RRect.fromRectAndRadius(
      h.inflate(2),
      const Radius.circular(14),
    );
    canvas.drawPath(
      Path.combine(PathOperation.difference, full, Path()..addRRect(spot)),
      dim,
    );
    canvas.drawRRect(
      spot,
      Paint()
        ..color = ring
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_SpotPainter old) => old.hole != hole || old.ring != ring;
}
