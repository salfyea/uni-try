import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/format/wib.dart';
import '../../core/state/loader.dart';
import '../../core/widgets/async_view.dart';
import '../../models/passport_stamp.dart';

/// Passport (M13): riwayat kegiatan yang sudah dicoba. Bukan sertifikat.
class PassportPage extends StatelessWidget {
  const PassportPage({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => Loader(() async {
      final stamps = await context.read<Repositories>().passport.stamps();
      return stamps..sort((a, b) => b.attendedAt.compareTo(a.attendedAt));
    })..load(),
    child: Scaffold(
      appBar: AppBar(title: const Text('Passport')),
      body: Consumer<Loader<List<PassportStamp>>>(
        builder: (context, loader, _) => AsyncView(
          state: loader.state,
          onRetry: loader.load,
          isEmpty: (List<PassportStamp> l) => l.isEmpty,
          emptyText: 'Belum ada stempel. Yuk coba satu kegiatan!',
          emptyAction: FilledButton(
            onPressed: () => context.go('/explore'),
            child: const Text('Jelajah'),
          ),
          builder: (List<PassportStamp> stamps) => ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${stamps.length} stempel',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const Text('Riwayat kegiatan yang sudah kamu coba.'),
                  ],
                ),
              ),
              for (final s in stamps)
                ListTile(
                  leading: const Icon(Icons.approval_outlined),
                  title: Text(s.activityTitle),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${s.providerName} · ${s.category}'),
                      Text(formatWibDate(s.attendedAt)),
                    ],
                  ),
                  isThreeLine: true,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
