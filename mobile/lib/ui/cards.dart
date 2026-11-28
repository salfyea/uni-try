import 'package:flutter/material.dart';

import 'palette.dart';
import 'widgets.dart';

/// Kartu daftar untuk kegiatan, sesi, atau tiket: label kecil, judul, beberapa baris info.
class ListingCard extends StatelessWidget {
  const ListingCard({
    super.key,
    required this.title,
    this.eyebrow,
    this.lines = const [],
    this.onTap,
    this.leading,
    this.trailing,
    this.footer,
  });

  final String title;
  final String? eyebrow;
  final List<String> lines;
  final VoidCallback? onTap;
  final Widget? leading;
  final Widget? trailing;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SoftCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 12)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eyebrow != null) ...[
                  Eyebrow(eyebrow!),
                  const SizedBox(height: 4),
                ],
                Text(title, style: text.titleMedium),
                for (final l in lines) ...[
                  const SizedBox(height: 3),
                  Text(
                    l,
                    style: text.bodySmall?.copyWith(color: context.hue.muted),
                  ),
                ],
                if (footer != null) ...[const SizedBox(height: 10), footer!],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
  }
}

/// Teks kecil dalam kotak berwarna, untuk alasan rekomendasi atau status.
class InfoChip extends StatelessWidget {
  const InfoChip(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color ?? h.forestSoft,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: h.ink, fontWeight: FontWeight.w600),
      ),
    );
  }
}
