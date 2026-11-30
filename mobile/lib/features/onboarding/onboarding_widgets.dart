import 'package:flutter/material.dart';

import '../../ui/palette.dart';
import '../../ui/pixel_art.dart';
import '../../ui/sprites.dart';
import '../../ui/widgets.dart';

/// Tiga langkah menuju Tri Quest. [current] mulai dari 0.
class OnboardingSteps extends StatelessWidget {
  const OnboardingSteps({super.key, required this.current});

  static const labels = ['Daftar', 'Verifikasi', 'Tri Quest'];
  final int current;

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    return Semantics(
      label: 'Langkah ${current + 1} dari ${labels.length}: ${labels[current]}',
      child: ExcludeSemantics(
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++) ...[
              if (i > 0)
                Expanded(
                  child: Container(
                    height: 3,
                    margin: const EdgeInsets.only(bottom: 18),
                    color: i <= current ? h.forest : h.line,
                  ),
                ),
              _Node(label: labels[i], done: i < current, active: i == current),
            ],
          ],
        ),
      ),
    );
  }
}

class _Node extends StatelessWidget {
  const _Node({required this.label, required this.done, required this.active});
  final String label;
  final bool done, active;

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    final filled = done || active;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: filled ? h.forest : h.card,
            border: Border.all(color: filled ? h.forest : h.line, width: 2),
            // Kotak bersudut kecil: terbaca sebagai petak pixel, bukan lingkaran.
            borderRadius: BorderRadius.circular(5),
          ),
          alignment: Alignment.center,
          child: done
              ? PixelSprite(Sprites.check, pixel: 1.6)
              : Container(
                  width: 8,
                  height: 8,
                  color: active ? h.onForest : h.line,
                ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: Type.eyebrow(active ? h.ink : h.muted).copyWith(fontSize: 10),
        ),
      ],
    );
  }
}

/// Tri berbicara: satu kalimat singkat yang menjelaskan layar ini.
class TriTip extends StatelessWidget {
  const TriTip(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      PixelSprite(Sprites.triHappy, pixel: 2.5),
      const SizedBox(width: 8),
      Expanded(
        child: SpeechBubble(
          tailLeft: 14,
          child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ),
    ],
  );
}

/// Kekuatan kata sandi untuk membantu, bukan memblokir: server hanya meminta 8 karakter.
class PasswordMeter extends StatelessWidget {
  const PasswordMeter(this.password, {super.key});
  final String password;

  /// 0 sampai 4.
  static int score(String p) {
    if (p.isEmpty) return 0;
    // Di bawah 8 karakter server menolaknya, jadi paling tinggi "masih lemah".
    if (p.length < 8) return 1;
    var s = 0;
    if (p.length >= 8) s++;
    if (p.length >= 12) s++;
    if (RegExp(r'[A-Za-z]').hasMatch(p) && RegExp(r'\d').hasMatch(p)) s++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(p) ||
        (RegExp(r'[a-z]').hasMatch(p) && RegExp(r'[A-Z]').hasMatch(p))) {
      s++;
    }
    return s.clamp(1, 4);
  }

  static const labels = ['', 'Masih lemah', 'Cukup', 'Bagus', 'Kuat'];

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    final s = score(password);
    final color = [h.line, h.coral, h.butter, h.mint, h.forest][s];
    return Row(
      children: [
        Expanded(
          child: PixelBar(
            key: const Key('password-meter'),
            value: s / 4,
            color: color,
            segments: 8,
            height: 8,
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 78,
          child: Text(
            labels[s],
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: h.muted),
          ),
        ),
      ],
    );
  }
}
