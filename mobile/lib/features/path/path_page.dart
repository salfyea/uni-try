import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/api/api_exception.dart';
import '../../core/format/wib.dart';
import '../../core/state/loader.dart';
import '../../core/widgets/async_view.dart';
import '../../models/path_plan.dart';
import '../../ui/palette.dart';
import '../../ui/widgets.dart';
import '../oprec/oprec_logic.dart';

/// Ringkasan percobaan Trial Class untuk server (sementara sampai endpoint trial, D3).
Future<List<TrialSummary>> trialSummaries(Repositories repos) async {
  final (attempts, lessons) = await (
    repos.trials.attempts(),
    repos.trials.lessons(),
  ).wait;
  final tags = {for (final l in lessons) l.id: l.tags};
  return [
    for (final a in attempts)
      TrialSummary(
        lessonId: a.lessonId,
        tags: tags[a.lessonId] ?? const [],
        rating: a.rating,
      ),
  ];
}

/// Stempel atau refleksi baru memperbarui jalur diam-diam; gagal (mis. kuota) tidak mengganggu.
void refreshPathInBackground(Repositories repos) =>
    trialSummaries(repos)
        .then(repos.paths.refresh)
        .then((_) {}, onError: (_) {});

/// Jalur tersimpan, atau dibuat sekali bila belum ada.
Future<PathPlan> loadPath(Repositories repos) async =>
    await repos.paths.current() ??
    await repos.paths.refresh(await trialSummaries(repos));

class PathPage extends StatelessWidget {
  const PathPage({super.key});

  @override
  Widget build(BuildContext context) {
    final repos = context.read<Repositories>();
    return ChangeNotifierProvider(
      create: (_) => Loader(() => loadPath(repos))..load(),
      child: Consumer<Loader<PathPlan>>(
        builder: (context, loader, _) => Scaffold(
          appBar: AppBar(
            title: const Text('Peta Jalur'),
            actions: [
              IconButton(
                tooltip: 'Perbarui jalur',
                icon: const Icon(Icons.refresh),
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  try {
                    await repos.paths.refresh(await trialSummaries(repos));
                  } catch (e) {
                    messenger.showSnackBar(
                      SnackBar(content: Text(errorMessage(e))),
                    );
                  }
                  await loader.load();
                },
              ),
            ],
          ),
          body: AsyncView(
            state: loader.state,
            onRetry: loader.load,
            builder: (PathPlan plan) => _PathView(plan, reload: loader.load),
          ),
        ),
      ),
    );
  }
}

class _PathView extends StatelessWidget {
  const _PathView(this.plan, {required this.reload});
  final PathPlan plan;
  final Future<void> Function() reload;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      if (plan.fromCache)
        const Text(
          'Jalur terakhir yang tersimpan. Tersambung lagi untuk memperbarui.',
        ),
      if (plan.isFallback)
        const Text('Disusun dengan aturan sederhana dari riwayatmu.'),
      if (!plan.isStartHere)
        const Text('Saran untuk dipertimbangkan, bukan jaminan diterima.'),
      const SizedBox(height: 12),
      for (final stage in plan.stages) ...[
        SectionHeader(eyebrow: 'Tahap', title: stage.title),
        const SizedBox(height: 8),
        for (final s in stage.steps) _StepNode(s, onChanged: reload),
        const SizedBox(height: 16),
      ],
    ],
  );
}

/// Simpul jalur vertikal: garis pixel di kiri, kartu langkah di kanan.
class _StepNode extends StatelessWidget {
  const _StepNode(this.step, {required this.onChanged});
  final PathStep step;
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    final now = context.read<Clock>()();
    final when = step.when;
    final past = when != null && when.isBefore(now);
    final faded = past || step.state == PathStepState.dismissed;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 12,
                height: 12,
                color: step.state == PathStepState.done ? h.forest : h.ink,
              ),
              Expanded(child: Container(width: 4, color: h.line)),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Opacity(
              opacity: faded ? 0.55 : 1,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: SoftCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        step.title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      for (final w in step.why) Text(w),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          _Badge(
                            step.verified
                                ? 'Terverifikasi'
                                : 'Perlu konfirmasi',
                          ),
                          if (when != null)
                            _Badge(
                              past ? 'Lewat tenggat' : formatWibDate(when),
                            ),
                          if (step.state == PathStepState.saved)
                            const _Badge('Tersimpan'),
                          if (step.state == PathStepState.done)
                            const _Badge('Selesai'),
                        ],
                      ),
                      Wrap(
                        spacing: 4,
                        children: [
                          if (_target(step) case final target?)
                            TextButton(
                              key: Key('open-${step.key}'),
                              onPressed: () => context.push(target.$1),
                              child: Text(target.$2),
                            ),
                          if (when != null && !past)
                            TextButton(
                              key: Key('calendar-${step.key}'),
                              onPressed: () => context.read<OpenLink>()(
                                googleCalendarUrl(
                                  title: step.title,
                                  day: wibDate(when),
                                  details: step.why.join('\n'),
                                ),
                              ),
                              child: const Text('Tambah ke kalender'),
                            ),
                          for (final (state, label) in [
                            (PathStepState.saved, 'Simpan'),
                            (PathStepState.done, 'Selesai'),
                            (PathStepState.dismissed, 'Abaikan'),
                          ])
                            if (step.state != state)
                              TextButton(
                                key: Key(
                                  '${state == PathStepState.saved
                                      ? 'save'
                                      : state == PathStepState.done
                                      ? 'done'
                                      : 'dismiss'}-${step.key}',
                                ),
                                onPressed: () async {
                                  await context
                                      .read<Repositories>()
                                      .paths
                                      .setState(step.key, state);
                                  await onChanged();
                                },
                                child: Text(label),
                              ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Ke mana langkah dibuka: (rute, label tombol).
  (String, String)? _target(PathStep s) => switch (s.kind) {
    'trial' => (
      s.ref == 'umum' ? '/trial' : '/trial?tag=${s.ref}',
      'Coba sekarang',
    ),
    'activity' => ('/activities/${s.ref}', 'Lihat kegiatan'),
    'unit' when s.ref.startsWith('org-') => (
      '/providers/${s.ref.substring(4)}',
      'Lihat penyelenggara',
    ),
    'unit' || 'committee' => ('/directory', 'Lihat panduan masuk'),
    _ => null,
  };
}

class _Badge extends StatelessWidget {
  const _Badge(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(border: Border.all(color: context.hue.line)),
    child: Text(label, style: Theme.of(context).textTheme.labelSmall),
  );
}
