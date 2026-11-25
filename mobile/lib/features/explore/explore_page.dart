import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/widgets/async_view.dart';
import '../../models/activity.dart';
import '../../models/enums.dart';
import '../matchmaker/profile_controller.dart';
import 'explore_controller.dart';
import 'labels.dart';

class ExplorePage extends StatelessWidget {
  const ExplorePage({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => ExploreController(
      context.read<Repositories>().catalog,
      campus:
          context.read<ProfileController>().profile?.campus ?? Campus.ganesha,
    ),
    child: Scaffold(
      appBar: AppBar(title: const Text('Jelajah')),
      body: Consumer<ExploreController>(
        builder: (context, c, _) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: TextField(
                key: const Key('search'),
                onChanged: c.search,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Cari kegiatan',
                ),
              ),
            ),
            _Chips<ActivityKind?>(
              options: {null: 'Semua', ...kindLabels},
              selected: c.kind,
              onSelected: c.setKind,
            ),
            _Chips<Campus>(
              options: campusLabels,
              selected: c.campus,
              onSelected: c.setCampus,
            ),
            Expanded(
              child: AsyncView(
                state: c.state,
                onRetry: c.retry,
                isEmpty: (List<Activity> l) => l.isEmpty,
                emptyText: 'Belum ada kegiatan untuk filter ini.',
                builder: (List<Activity> list) => ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (_, i) => ListTile(
                    title: Text(list[i].title),
                    subtitle: Text(
                      '${list[i].provider.name} · ${kindLabels[list[i].kind]}',
                    ),
                    onTap: () => context.push('/activities/${list[i].id}'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Chips<T> extends StatelessWidget {
  const _Chips({
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    child: Row(
      children: [
        for (final e in options.entries)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(e.value),
              selected: e.key == selected,
              onSelected: (_) => onSelected(e.key),
            ),
          ),
      ],
    ),
  );
}
