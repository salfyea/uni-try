import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/format/wib.dart';
import '../../core/state/loader.dart';
import '../../core/widgets/async_view.dart';
import '../../models/recommendation.dart';

class RecommendationsPage extends StatelessWidget {
  const RecommendationsPage({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) =>
        Loader(context.read<Repositories>().recommendations.fetch)..load(),
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Rekomendasi untukmu'),
        actions: [
          TextButton(
            onPressed: () => context.go('/home'),
            child: const Text('Ke Beranda'),
          ),
        ],
      ),
      body: Consumer<Loader<List<Recommendation>>>(
        builder: (context, loader, _) => AsyncView(
          state: loader.state,
          onRetry: loader.load,
          isEmpty: (List<Recommendation> l) => l.isEmpty,
          emptyText: 'Belum ada kegiatan yang cocok. Coba ubah preferensi.',
          emptyAction: OutlinedButton(
            onPressed: () => context.go('/quiz'),
            child: const Text('Ubah preferensi'),
          ),
          builder: (List<Recommendation> recs) => ListView.separated(
            itemCount: recs.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, i) => _RecommendationTile(recs[i]),
          ),
        ),
      ),
    ),
  );
}

class _RecommendationTile extends StatelessWidget {
  const _RecommendationTile(this.rec);
  final Recommendation rec;

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: () => context.push('/activities/${rec.activity.id}'),
    title: Text(rec.activity.title),
    subtitle: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(rec.activity.provider.name),
        Text(formatWibRange(rec.session.startsAt, rec.session.endsAt)),
        for (final reason in rec.reasons.take(2))
          Text(reason, style: Theme.of(context).textTheme.bodySmall),
      ],
    ),
    isThreeLine: true,
  );
}
