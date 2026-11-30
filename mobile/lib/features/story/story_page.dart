import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/state/async_state.dart';
import '../../core/state/loader.dart';
import '../../core/widgets/async_view.dart';
import '../../models/activity.dart';
import '../../models/directory.dart';
import '../../models/tag.dart';
import '../../ui/cards.dart';
import '../../ui/palette.dart';
import '../../ui/pixel_art.dart';
import '../../ui/sprites.dart';
import '../../ui/widgets.dart';
import '../directory/directory_page.dart';
import '../matchmaker/profile_controller.dart';
import 'story_match.dart';

const _examples = [
  'Pengen coba drone dan robot, cari teman satu minat, tapi jangan yang terlalu sibuk',
  'Suka nyanyi atau main musik, yang santai dan gratis',
  'Mau belajar bikin startup dan ketemu orang yang sama-sama mau mulai usaha',
];

const _topicIdeas = ['musik', 'robot', 'olahraga', 'film', 'bisnis', 'relawan'];

typedef _StoryData = ({List<Activity> activities, Directory directory});

/// Cari lewat cerita: pengguna menulis bebas, hasilnya kegiatan dan unit beserta alasannya.
/// Semua dihitung di perangkat; teksnya tidak dikirim ke mana pun.
class StoryPage extends StatelessWidget {
  const StoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final repos = context.read<Repositories>();
    return ChangeNotifierProvider(
      create: (_) => Loader<_StoryData>(() async {
        final (activities, directory) = await (
          repos.catalog.activities(),
          repos.directory.search(''),
        ).wait;
        return (activities: activities, directory: directory);
      })..load(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Cari lewat cerita')),
        body: Consumer<Loader<_StoryData>>(
          builder: (context, loader, _) => AsyncView(
            state: loader.state,
            onRetry: loader.load,
            builder: (_StoryData data) => _StoryBody(data),
          ),
        ),
      ),
    );
  }
}

class _StoryBody extends StatefulWidget {
  const _StoryBody(this.data);
  final _StoryData data;

  @override
  State<_StoryBody> createState() => _StoryBodyState();
}

class _StoryBodyState extends State<_StoryBody> {
  final _text = TextEditingController();
  List<StoryHit>? _hits;
  late List<MatchDoc> _docs;

  @override
  void initState() {
    super.initState();
    final tags = switch (context.read<ProfileController>().tags) {
      AsyncData(:final value) => value,
      _ => const <Tag>[],
    };
    final labels = {for (final t in tags) t.slug: t.label};
    _docs = [
      for (final a in widget.data.activities)
        docFromActivity(a, tagLabels: labels),
      for (final o in widget.data.directory.orgs) docFromOrg(o),
    ];
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _search() {
    FocusScope.of(context).unfocus();
    setState(() => _hits = matchStory(_text.text, _docs));
  }

  void _open(StoryHit hit) {
    final activity = hit.doc.activity;
    if (activity != null) {
      context.push('/activities/${activity.id}');
      return;
    }
    final org = hit.doc.org!;
    showDirectoryDetail(
      context,
      title: org.name,
      eyebrow: hit.doc.subtitle,
      summary: org.summary,
      guide: widget.data.directory.guides[org.guideId],
      topics: org.topics,
      instagram: org.instagram,
      sources: org.sources,
    );
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    final text = Theme.of(context).textTheme;
    final hits = _hits;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        const SectionHeader(
          eyebrow: 'Ceritakan maumu',
          title: 'Kamu mau dapat apa dari kampus?',
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('story-input'),
          controller: _text,
          minLines: 3,
          maxLines: 5,
          maxLength: maxStoryLength,
          textInputAction: TextInputAction.newline,
          decoration: const InputDecoration(
            hintText: 'Tulis dengan bahasamu sendiri…',
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final e in _examples)
              ActionChip(
                label: Text(
                  e.length > 38 ? '${e.substring(0, 36)}…' : e,
                  key: Key('example-${_examples.indexOf(e)}'),
                ),
                onPressed: () => setState(() {
                  _text.text = e;
                  _hits = null;
                }),
              ),
          ],
        ),
        const SizedBox(height: 16),
        FilledButton(
          key: const Key('story-go'),
          onPressed: _search,
          child: const Text('Cari yang cocok'),
        ),
        const SizedBox(height: 8),
        Text(
          'Dihitung di perangkatmu. Ceritamu tidak dikirim ke mana pun.',
          style: text.bodySmall,
        ),
        const SizedBox(height: 24),
        if (hits != null && hits.isEmpty) _empty(context),
        if (hits != null && hits.isNotEmpty) ...[
          SectionHeader(
            eyebrow: 'Yang cocok',
            title: '${hits.length} pilihan untukmu',
          ),
          const SizedBox(height: 12),
          for (final hit in hits) ...[
            ListingCard(
              eyebrow: hit.doc.activity != null ? 'Kegiatan' : 'Unit',
              title: hit.doc.title,
              lines: [hit.doc.subtitle, ...hit.reasons],
              leading: PixelSprite(
                hit.doc.activity != null ? Sprites.bolt : Sprites.book,
                pixel: 3,
              ),
              onTap: () => _open(hit),
            ),
            const SizedBox(height: 10),
          ],
        ],
        SizedBox(height: hits == null ? 0 : 4),
        if (hits == null)
          Text(
            'Makin spesifik makin baik. Sebut topik, suasana yang kamu suka, dan kampusmu.',
            style: text.bodySmall?.copyWith(color: h.muted),
          ),
      ],
    );
  }

  Widget _empty(BuildContext context) => SoftCard(
    child: Column(
      children: [
        PixelSprite(Sprites.triIdle, pixel: 3),
        const SizedBox(height: 10),
        Text(
          'Belum ada yang cocok dengan ceritamu. Coba kata lain, misalnya yang di bawah ini.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in _topicIdeas)
              ActionChip(
                label: Text(t),
                onPressed: () => setState(() {
                  _text.text = t;
                  _hits = matchStory(t, _docs);
                }),
              ),
          ],
        ),
      ],
    ),
  );
}
