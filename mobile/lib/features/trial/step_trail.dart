import 'package:flutter/material.dart';

import '../../ui/palette.dart';

/// Jejak langkah bernama. Di layar sempit hanya nama langkah sekarang yang ditulis.
class StepTrail extends StatelessWidget {
  const StepTrail({super.key, required this.labels, required this.index});
  final List<String> labels;

  /// Sama dengan jumlah langkah berarti kelas sudah selesai.
  final int index;

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    final text = Theme.of(context).textTheme;
    final done = index >= labels.length;
    final now = done
        ? 'Selesai'
        : 'Langkah ${index + 1} dari ${labels.length} · ${labels[index]}';
    return Semantics(
      label: now,
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 560;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(now, style: text.titleSmall),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < labels.length; i++)
                      Expanded(
                        child: Column(
                          children: [
                            Container(
                              height: 8,
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              decoration: BoxDecoration(
                                color: i < index
                                    ? h.forest
                                    : i == index
                                    ? h.butter
                                    : h.sunken,
                                border: Border.all(color: h.line),
                              ),
                            ),
                            if (wide) ...[
                              const SizedBox(height: 4),
                              Text(
                                labels[i],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: i == index
                                    ? text.labelLarge
                                    : text.bodySmall,
                              ),
                            ],
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
