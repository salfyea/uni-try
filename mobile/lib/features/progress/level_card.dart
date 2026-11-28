import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../ui/avatar.dart';
import '../../ui/palette.dart';
import '../../ui/widgets.dart';
import '../avatar/avatar_controller.dart';
import 'progress_controller.dart';

/// Kartu karakter: avatar berpakaian sesuai level, bilah XP, dan judul level.
class LevelCard extends StatelessWidget {
  const LevelCard({super.key});

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    final p = context.watch<ProgressController>().progress;
    final avatar = context.watch<AvatarController>().spec;
    return SoftCard(
      onTap: () => context.go('/passport'),
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: h.forestSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.bottomCenter,
            child: PixelAvatar(avatar, pixel: 4, semanticLabel: 'Karaktermu'),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Eyebrow('Level ${p.level}'),
                const SizedBox(height: 2),
                Text(p.title, style: Type.pixelTitle(h.ink, size: 21)),
                const SizedBox(height: 8),
                PixelBar(value: p.levelFraction, color: h.berry),
                const SizedBox(height: 6),
                Text(
                  p.isMaxLevel
                      ? '${p.xp} XP · level tertinggi'
                      : '${p.xpIntoLevel} / ${p.xpForLevel} XP ke level berikutnya',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
