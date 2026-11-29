import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/persona.dart';
import '../../ui/pixel_art.dart';
import '../../ui/sprites.dart';
import '../../ui/widgets.dart';

/// Kartu Persona untuk Reveal dan halaman Persona. Selalu memberi label "bukan diagnosis".
class PersonaCard extends StatelessWidget {
  const PersonaCard(this.persona, {super.key});
  final Persona persona;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget list(String title, List<String> items) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: text.titleSmall),
          for (final i in items) Text('• $i'),
        ],
      ),
    );
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PixelSprite(Sprites.triHappy, pixel: 3),
              const SizedBox(width: 12),
              Expanded(child: Text(persona.name, style: text.headlineSmall)),
            ],
          ),
          const SizedBox(height: 8),
          Text(persona.summary),
          const SizedBox(height: 8),
          Text(
            'Bahan refleksi, bukan diagnosis psikologis.',
            style: text.labelMedium,
          ),
          if (persona.isFallback)
            Text(
              'Hasil ini dibuat dengan versi berbasis aturan, bukan AI.',
              style: text.labelMedium,
            ),
          list('Kekuatan', persona.strengths),
          list('Perlu diperhatikan', persona.watchOuts),
          list('Lingkungan yang cocok', persona.environments),
          list('Peran yang bisa dicoba', [
            for (final (label, why) in persona.roles) '$label: $why',
          ]),
          if (persona.matches.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Cocok dengan', style: text.titleSmall),
            for (final m in persona.matches)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(m.name ?? m.reason),
                subtitle: m.name == null ? null : Text(m.reason),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push(
                  m.kind == 'activity' ? '/activities/${m.ref}' : '/directory',
                ),
              ),
          ],
        ],
      ),
    );
  }
}
