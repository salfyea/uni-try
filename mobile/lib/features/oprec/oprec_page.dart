import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/format/wib.dart';
import '../../core/state/loader.dart';
import '../../core/widgets/async_view.dart';
import '../../models/directory.dart';
import '../../models/oprec.dart';
import '../../ui/cards.dart';
import '../../ui/palette.dart';
import '../../ui/pixel_art.dart';
import '../../ui/sprites.dart';
import '../../ui/widgets.dart';
import '../directory/directory_page.dart';
import 'oprec_logic.dart';

typedef _OprecData = ({List<OprecItem> open, Directory directory});

/// Kalender oprec: yang sedang dibuka di UniTRY, kepanitiaan yang biasanya buka bulan ini atau
/// bulan depan, dan pengingat ke Google Kalender.
class OprecPage extends StatelessWidget {
  const OprecPage({super.key});

  @override
  Widget build(BuildContext context) {
    final repos = context.read<Repositories>();
    return ChangeNotifierProvider(
      create: (_) => Loader<_OprecData>(() async {
        final (open, directory) = await (
          repos.catalog.openRecruitments(),
          repos.directory.search(''),
        ).wait;
        return (open: open, directory: directory);
      })..load(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Kalender oprec')),
        body: Consumer<Loader<_OprecData>>(
          builder: (context, loader, _) => AsyncView(
            state: loader.state,
            onRetry: loader.load,
            builder: (_OprecData data) => _OprecBody(data),
          ),
        ),
      ),
    );
  }
}

class _OprecBody extends StatelessWidget {
  const _OprecBody(this.data);
  final _OprecData data;

  Future<void> _open(BuildContext context, Uri uri) async {
    final messenger = ScaffoldMessenger.of(context);
    bool ok;
    try {
      ok = await context.read<OpenLink>()(uri);
    } catch (_) {
      ok = false;
    }
    if (!ok) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Tautan tidak bisa dibuka.')),
      );
    }
  }

  Widget _remind(BuildContext context, Key key, String label, Uri uri) =>
      OutlinedButton(
        key: key,
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
        onPressed: () => _open(context, uri),
        child: Text(label),
      );

  @override
  Widget build(BuildContext context) {
    final now = context.read<Clock>()();
    final h = context.hue;
    final text = Theme.of(context).textTheme;

    final committees = <WindowPhase, List<(DirectoryCommittee, MonthWindow?)>>{
      for (final p in WindowPhase.values) p: [],
    };
    for (final c in data.directory.committees) {
      final window = parseMonthWindow(c.window);
      final phase = c.isClosed || window == null
          ? WindowPhase.later
          : windowPhase(window, now);
      committees[phase]!.add((c, window));
    }

    Widget committeeCard(
      (DirectoryCommittee, MonthWindow?) entry,
      WindowPhase phase,
    ) {
      final (c, window) = entry;
      final label = c.isClosed
          ? 'Oprec tahun ini sudah ditutup'
          : window == null
          ? 'Jadwal belum diketahui'
          : 'Biasanya ${windowLabel(window)}';
      final reminderDay = c.isClosed || window == null
          ? null
          : phase == WindowPhase.open
          ? closingReminder(window, now)
          : nextOpening(window, now);
      return ListingCard(
        eyebrow: c.category,
        title: c.name,
        lines: [c.organizer, label],
        leading: PixelSprite(Sprites.flag, pixel: 3),
        onTap: () => showDirectoryDetail(
          context,
          title: c.name,
          eyebrow: '${c.category} · ${c.organizer}',
          summary: c.summary,
          guide: data.directory.guides[c.guideId],
          sources: c.sources,
          committee: c,
        ),
        footer: reminderDay == null
            ? null
            : _remind(
                context,
                Key('oprec-remind-${c.id}'),
                phase == WindowPhase.open
                    ? 'Ingatkan pertengahan bulan penutup'
                    : 'Ingatkan saat dibuka',
                googleCalendarUrl(
                  title: phase == WindowPhase.open
                      ? 'Cek oprec ${c.name}'
                      : 'Oprec ${c.name} biasanya dibuka',
                  day: reminderDay,
                  details:
                      'Perkiraan jendela rekrutmen ${windowLabel(window!)}. Info ini belum terverifikasi, jadi cek kanal resmi unit. Panduan bergabung ada di UniTRY, menu Direktori ITB.',
                ),
              ),
      );
    }

    List<Widget> section(String eyebrow, String title, List<Widget> cards) => [
      SectionHeader(eyebrow: eyebrow, title: title),
      const SizedBox(height: 12),
      for (final card in cards) ...[card, const SizedBox(height: 10)],
      const SizedBox(height: 18),
    ];

    final opening = committees[WindowPhase.open]!;
    final soon = committees[WindowPhase.soon]!;
    final later = committees[WindowPhase.later]!;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        SoftCard(
          color: h.forestSoft,
          borderColor: h.forestSoft,
          child: Text(
            'Yang di UniTRY punya tenggat resmi dari penyelenggaranya. Jadwal kepanitiaan adalah perkiraan dari pola tahun-tahun sebelumnya, jadi tetap cek kanal resminya.',
            style: text.bodyMedium,
          ),
        ),
        const SizedBox(height: 20),
        ...section(
          'Sedang dibuka',
          'Di UniTRY',
          data.open.isEmpty
              ? [
                  SoftCard(
                    child: Row(
                      children: [
                        PixelSprite(Sprites.triIdle, pixel: 2),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Belum ada penyelenggara yang membuka oprec saat ini.',
                          ),
                        ),
                      ],
                    ),
                  ),
                ]
              : [
                  for (final item in data.open)
                    ListingCard(
                      eyebrow: item.category.isEmpty ? 'Oprec' : item.category,
                      title: item.name,
                      lines: [deadlineLabel(item.until, now)],
                      leading: PixelSprite(Sprites.flag, pixel: 3),
                      onTap: () =>
                          context.push('/providers/${item.providerId}'),
                      footer: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (item.safeJoinUri != null)
                            FilledButton.tonal(
                              key: Key('oprec-join-${item.providerId}'),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 44),
                              ),
                              onPressed: () =>
                                  _open(context, item.safeJoinUri!),
                              child: const Text('Daftar'),
                            ),
                          _remind(
                            context,
                            Key('oprec-remind-${item.providerId}'),
                            'Ingatkan',
                            googleCalendarUrl(
                              title: 'Oprec ${item.name} ditutup',
                              day: deadlineReminder(item.until, now),
                              details:
                                  'Batas akhir ${formatWibDate(item.until)}.${item.safeJoinUri == null ? '' : '\nDaftar di ${item.safeJoinUri}'}',
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
        ),
        if (opening.isNotEmpty)
          ...section('Perkiraan', 'Kepanitiaan yang biasanya buka sekarang', [
            for (final e in opening) committeeCard(e, WindowPhase.open),
          ]),
        if (soon.isNotEmpty)
          ...section('Bulan depan', 'Segera dibuka', [
            for (final e in soon) committeeCard(e, WindowPhase.soon),
          ]),
        if (later.isNotEmpty)
          ...section('Nanti', 'Jadwal lainnya', [
            for (final e in later) committeeCard(e, WindowPhase.later),
          ]),
      ],
    );
  }
}
