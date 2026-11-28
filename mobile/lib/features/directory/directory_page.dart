import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/widgets/async_view.dart';
import '../../models/directory.dart';
import '../../ui/cards.dart';
import '../../ui/palette.dart';
import '../../ui/pixel_art.dart';
import '../../ui/sprites.dart';
import '../../ui/widgets.dart';
import 'directory_controller.dart';

/// Direktori ITB: UKM, HMPS, komunitas, dan kepanitiaan beserta cara bergabungnya.
class DirectoryPage extends StatelessWidget {
  const DirectoryPage({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => DirectoryController(context.read<Repositories>().directory),
    child: Scaffold(
      appBar: AppBar(title: const Text('Direktori ITB')),
      body: Consumer<DirectoryController>(
        builder: (context, c, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: TextField(
                key: const Key('directory-search'),
                onChanged: c.search,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Cari UKM, himpunan, atau panitia',
                ),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  for (final f in DirectoryFilter.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(f.label),
                        selected: f == c.filter,
                        onSelected: (_) => c.setFilter(f),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: AsyncView(
                state: c.state,
                onRetry: c.retry,
                isEmpty: (Directory d) =>
                    c.orgsOf(d).isEmpty && c.committeesOf(d).isEmpty,
                emptyText:
                    'Tidak ada yang cocok. Coba kata kunci atau jenis lain.',
                builder: (Directory d) => _Results(d, c),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Results extends StatelessWidget {
  const _Results(this.data, this.controller);
  final Directory data;
  final DirectoryController controller;

  @override
  Widget build(BuildContext context) {
    final orgs = controller.orgsOf(data);
    final committees = controller.committeesOf(data);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            'Data dari sumber kemahasiswaan ITB. Jadwal oprec sering berubah, jadi cek kanal resmi tiap unit.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        if (committees.isNotEmpty) ...[
          SectionHeader(
            eyebrow: 'Tahunan',
            title: 'Kepanitiaan',
            action: Eyebrow('${committees.length}'),
          ),
          const SizedBox(height: 12),
          for (final c in committees) ...[
            ListingCard(
              eyebrow: c.category,
              title: c.name,
              lines: [c.organizer, c.summary],
              leading: PixelSprite(Sprites.flag, pixel: 3),
              onTap: () => _open(
                context,
                title: c.name,
                eyebrow: '${c.category} · ${c.organizer}',
                summary: c.summary,
                guideId: c.guideId,
                committee: c,
                sources: c.sources,
              ),
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 14),
        ],
        if (orgs.isNotEmpty) ...[
          SectionHeader(
            eyebrow: 'Unit & komunitas',
            title: 'Organisasi',
            action: Eyebrow('${orgs.length}'),
          ),
          const SizedBox(height: 12),
          for (final o in orgs) ...[
            ListingCard(
              eyebrow: [o.type, if (o.group.isNotEmpty) o.group].join(' · '),
              title: o.name,
              lines: [o.summary],
              leading: PixelSprite(_artFor(o), pixel: 3),
              onTap: () => _open(
                context,
                title: o.name,
                eyebrow: [o.type, if (o.group.isNotEmpty) o.group].join(' · '),
                summary: o.summary,
                guideId: o.guideId,
                topics: o.topics,
                instagram: o.instagram,
                sources: o.sources,
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ],
    );
  }

  PixelArt _artFor(DirectoryOrg o) => switch (o.type) {
    'UKM' => Sprites.heart,
    'HMPS' => Sprites.book,
    _ => Sprites.pin,
  };

  void _open(
    BuildContext context, {
    required String title,
    required String eyebrow,
    required String summary,
    required String guideId,
    List<String> topics = const [],
    String? instagram,
    List<String> sources = const [],
    DirectoryCommittee? committee,
  }) => showDirectoryDetail(
    context,
    title: title,
    eyebrow: eyebrow,
    summary: summary,
    guide: data.guides[guideId],
    topics: topics,
    instagram: instagram,
    sources: sources,
    committee: committee,
  );
}

/// Rincian satu unit atau kepanitiaan beserta cara bergabungnya. Dipakai juga oleh pencarian cerita.
Future<void> showDirectoryDetail(
  BuildContext context, {
  required String title,
  required String eyebrow,
  required String summary,
  DirectoryGuide? guide,
  List<String> topics = const [],
  String? instagram,
  List<String> sources = const [],
  DirectoryCommittee? committee,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.85,
    maxChildSize: 0.95,
    builder: (context, scroll) => _Detail(
      scroll: scroll,
      title: title,
      eyebrow: eyebrow,
      summary: summary,
      guide: guide,
      topics: topics,
      instagram: instagram,
      sources: sources,
      committee: committee,
    ),
  ),
);

class _Detail extends StatelessWidget {
  const _Detail({
    required this.scroll,
    required this.title,
    required this.eyebrow,
    required this.summary,
    required this.guide,
    required this.topics,
    required this.instagram,
    required this.sources,
    required this.committee,
  });

  final ScrollController scroll;
  final String title;
  final String eyebrow;
  final String summary;
  final DirectoryGuide? guide;
  final List<String> topics;
  final String? instagram;
  final List<String> sources;
  final DirectoryCommittee? committee;

  Future<void> _link(BuildContext context, String url) async {
    final messenger = ScaffoldMessenger.of(context);
    bool ok;
    try {
      ok = await context.read<OpenLink>()(Uri.parse(url));
    } catch (_) {
      ok = false;
    }
    if (!ok) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Tautan tidak bisa dibuka.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    final text = Theme.of(context).textTheme;
    final links = [
      ...sources,
      ...?guide?.sources.where((s) => !sources.contains(s)),
    ];
    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
      children: [
        Eyebrow(eyebrow),
        const SizedBox(height: 6),
        Semantics(header: true, child: Text(title, style: text.headlineSmall)),
        const SizedBox(height: 10),
        Text(summary, style: text.bodyLarge),
        if (committee != null) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              InfoChip(
                committee!.isClosed
                    ? 'Oprec ditutup'
                    : 'Info oprec belum terverifikasi',
                color: committee!.isClosed
                    ? h.coral.withValues(alpha: 0.3)
                    : h.butter.withValues(alpha: 0.4),
              ),
              if (committee!.window.isNotEmpty)
                InfoChip(
                  'Biasanya buka: ${committee!.window}',
                  color: h.sky.withValues(alpha: 0.28),
                ),
            ],
          ),
        ],
        if (topics.isNotEmpty) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final t in topics) InfoChip(t)],
          ),
        ],
        if (guide != null) ...[
          const SizedBox(height: 24),
          SectionHeader(eyebrow: 'Cara bergabung', title: guide!.title),
          const SizedBox(height: 12),
          if (guide!.eligibility != null) ...[
            SoftCard(
              color: h.forestSoft,
              borderColor: h.forestSoft,
              child: Text(guide!.eligibility!, style: text.bodyMedium),
            ),
            const SizedBox(height: 12),
          ],
          for (var i = 0; i < guide!.steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: h.butter.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${i + 1}',
                      style: Type.pixelTitle(h.ink, size: 16),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(guide!.steps[i], style: text.bodyMedium),
                    ),
                  ),
                ],
              ),
            ),
          if (guide!.flow.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Eyebrow('Alur yang umum'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (var i = 0; i < guide!.flow.length; i++) ...[
                  if (i > 0)
                    Text('›', style: Type.pixelTitle(h.muted, size: 18)),
                  InfoChip(guide!.flow[i]),
                ],
              ],
            ),
          ],
        ],
        const SizedBox(height: 24),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (instagram != null)
              FilledButton.tonal(
                onPressed: () => _link(context, instagram!),
                child: const Text('Buka Instagram'),
              ),
            for (var i = 0; i < links.length; i++)
              OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: () => _link(context, links[i]),
                child: Text(
                  links.length == 1 ? 'Sumber resmi' : 'Sumber ${i + 1}',
                ),
              ),
          ],
        ),
      ],
    );
  }
}
