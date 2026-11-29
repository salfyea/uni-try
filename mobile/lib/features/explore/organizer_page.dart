import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../trial/trial_shortcut.dart';
import '../../app.dart';
import '../../core/format/wib.dart';
import '../../core/state/loader.dart';
import '../../core/widgets/async_view.dart';
import '../../models/organizer.dart';
import 'labels.dart';

/// Profil penyelenggara (M07).
class OrganizerPage extends StatelessWidget {
  const OrganizerPage({super.key, required this.id});
  final int id;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) =>
        Loader(() => context.read<Repositories>().catalog.organizer(id))
          ..load(),
    child: Scaffold(
      appBar: AppBar(title: const Text('Penyelenggara')),
      body: Consumer<Loader<Organizer>>(
        builder: (_, loader, _) => AsyncView(
          state: loader.state,
          onRetry: loader.load,
          builder: (Organizer o) => _OrganizerBody(o),
        ),
      ),
    ),
  );
}

class _OrganizerBody extends StatelessWidget {
  const _OrganizerBody(this.o);
  final Organizer o;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final oprecOpen = o.isOprecOpen(context.read<Clock>()());
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(o.name, style: text.headlineSmall),
        Text('${organizerTypeLabels[o.type]} · ${o.category}'),
        const SizedBox(height: 8),
        Text(o.description),
        if (oprecOpen) ...[
          const SizedBox(height: 12),
          Text(
            'Oprec dibuka s.d. ${formatWibDate(o.oprecUntil!)}',
            style: text.titleSmall,
          ),
          if (o.safeJoinUri != null)
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonal(
                onPressed: () => context.read<OpenLink>()(o.safeJoinUri!),
                child: const Text('Buka formulir resmi'),
              ),
            ),
        ],
        TrialShortcut(tags: o.activities.expand((a) => a.tags)),
        const SizedBox(height: 16),
        Text('Kegiatan', style: text.titleMedium),
        if (o.activities.isEmpty) const Text('Belum ada kegiatan.'),
        for (final a in o.activities)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(a.title),
            subtitle: Text(kindLabels[a.kind]!),
            onTap: () => context.push('/activities/${a.id}'),
          ),
      ],
    );
  }
}
