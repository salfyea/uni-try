import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/api/api_exception.dart';
import '../../core/state/async_state.dart';
import '../../core/state/loader.dart';
import '../../core/widgets/async_view.dart';
import '../../models/trial_lesson.dart';
import '../../ui/pixel_art.dart';
import '../../ui/sprites.dart';
import '../../ui/widgets.dart';
import '../path/path_page.dart';
import 'step_trail.dart';
import 'tri_code_board.dart';
import 'ui_mock.dart';
import 'ui_stage.dart';

/// Daftar Trial Class; `tag` menyaring sesuai minat.
class TrialListPage extends StatelessWidget {
  const TrialListPage({super.key, this.tag});
  final String? tag;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => Loader(context.read<Repositories>().trials.lessons)..load(),
    child: Scaffold(
      appBar: AppBar(title: const Text('Coba dulu')),
      body: Consumer<Loader<List<TrialLesson>>>(
        builder: (context, loader, _) => AsyncView(
          state: loader.state,
          onRetry: loader.load,
          isEmpty: (List<TrialLesson> l) => _filter(l).isEmpty,
          emptyText: 'Belum ada kelas untuk minat ini.',
          builder: (List<TrialLesson> all) => ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Mini-kelas 5 sampai 10 menit. Tidak ada nilai, cukup dicoba.',
              ),
              const SizedBox(height: 12),
              for (final l in _filter(all))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SoftCard(
                    onTap: () => context.push('/trial/${l.id}'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          '${l.estMinutes} menit · ${l.providerName ?? 'Tim UniTRY'}',
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );

  List<TrialLesson> _filter(List<TrialLesson> all) =>
      tag == null ? all : all.where((l) => l.tags.contains(tag)).toList();
}

class TrialPage extends StatelessWidget {
  const TrialPage({super.key, required this.id, this.fromQuest = false});
  final int id;

  /// Dibuka dari Tri Quest: hasil hanya menawarkan kembali, agar pengguna baru tidak tersesat.
  final bool fromQuest;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) =>
        Loader(() => context.read<Repositories>().trials.lesson(id))..load(),
    child: Consumer<Loader<TrialLesson>>(
      builder: (_, loader, _) => switch (loader.state) {
        AsyncData(:final value) => _LessonRun(value, fromQuest: fromQuest),
        _ => Scaffold(
          appBar: AppBar(title: const Text('Coba dulu')),
          body: AsyncView(
            state: loader.state,
            onRetry: loader.load,
            builder: (_) => const SizedBox(),
          ),
        ),
      },
    ),
  );
}

class _LessonRun extends StatefulWidget {
  const _LessonRun(this.lesson, {required this.fromQuest});
  final TrialLesson lesson;
  final bool fromQuest;

  @override
  State<_LessonRun> createState() => _LessonRunState();
}

class _LessonRunState extends State<_LessonRun> {
  int _index = 0;
  bool _done = false; // langkah sekarang sudah dijawab
  final _signals = <String>[];
  final _design = ScreenDesign();
  final _scroll = ScrollController();
  int? _rating;
  bool _saving = false;
  String? _error;
  String _note = '';

  TrialLesson get _l => widget.lesson;
  bool get _finished => _index >= _l.steps.length;

  void _complete([String? signal]) => setState(() {
    _done = true;
    if (signal != null) _signals.add(signal);
  });

  void _next() {
    // Langkah baru selalu dibaca dari atas.
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _index++;
      _done = !_finished && _startsDone(_l.steps[_index]);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Langkah yang tidak menunggu jawaban atau tindakan.
  bool _startsDone(TrialStep s) => s.stage != null
      ? !s.stage!.kind.interactive
      : s is InfoStep || s is ReflectStep;

  Future<void> _rate(int value) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final repos = context.read<Repositories>();
    try {
      await repos.trials.saveAttempt(
        TrialAttempt(
          lessonId: _l.id,
          finishedAt: context.read<Clock>()(),
          rating: value,
          signals: List.of(_signals),
          note: _note,
        ),
      );
      if (mounted) {
        setState(() => _rating = value);
        refreshPathInBackground(repos);
      }
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _done = _startsDone(_l.steps.first);
  }

  @override
  Widget build(BuildContext context) {
    final step = _finished ? null : _l.steps[_index];
    final skippable =
        step is BlocksStep ||
        step is FixCodeStep ||
        (step?.stage?.kind.interactive ?? false);
    final labels = [for (final s in _l.steps) ?s.label];
    final upcoming = _index + 1 < _l.steps.length
        ? _l.steps[_index + 1].label
        : null;
    return Scaffold(
      appBar: AppBar(title: Text(_l.title)),
      body: LayoutBuilder(
        builder: (context, box) => ListView(
          controller: _scroll,
          // Di layar lebar isinya tetap di tengah, tidak melar.
          padding: EdgeInsets.symmetric(
            horizontal: box.maxWidth > 992 ? (box.maxWidth - 960) / 2 : 16,
            vertical: 16,
          ),
          children: [
            if (labels.length == _l.steps.length)
              StepTrail(labels: labels, index: _index)
            else
              PixelBar(value: _finished ? 1 : _index / _l.steps.length),
            const SizedBox(height: 16),
            if (step == null)
              _result()
            else
              KeyedSubtree(key: ValueKey(_index), child: _stepView(step)),
          ],
        ),
      ),
      bottomNavigationBar: step == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    if (skippable)
                      TextButton(
                        key: const Key('trial-skip'),
                        onPressed: _next,
                        child: const Text('Lewati'),
                      ),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        heightFactor: 1,
                        child: FilledButton(
                          key: const Key('trial-next'),
                          onPressed: _done ? _next : null,
                          child: Text(
                            upcoming == null ? 'Lanjut' : 'Lanjut ke $upcoming',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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

  Widget _stepView(TrialStep step) => step.stage != null
      ? StageView(spec: step.stage!, design: _design, onDone: _complete)
      : _plainStep(step);

  Widget _plainStep(TrialStep step) => switch (step) {
    InfoStep(:final text) => _TriSays(text),
    ChoiceStep() => _Choice(step, onAnswer: _complete),
    ScenarioStep() => _Scenario(step, onAnswer: _complete),
    BlocksStep() => TriCodeBoard(step: step, onWin: () => _complete()),
    FixCodeStep() => _FixCode(step, onFixed: _complete),
    PredictStep() => _Predict(step, onAnswer: _complete),
    ReflectStep(:final prompt) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _TriSays(prompt),
        TextField(
          onChanged: (value) => _note = value,
          maxLength: 280,
          decoration: InputDecoration(
            labelText: 'Catatan untukmu sendiri (opsional)',
          ),
        ),
      ],
    ),
  };

  Widget _result() {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _TriSays(
          'Kelas selesai! Tidak ada nilai, yang penting kamu sudah mencoba.',
        ),
        const SizedBox(height: 16),
        Text('Seberapa seru kelas ini?', style: text.titleMedium),
        Row(
          children: [
            for (var i = 1; i <= 5; i++)
              IconButton(
                key: Key('rating-$i'),
                tooltip: '$i dari 5',
                icon: Icon(
                  _rating != null && i <= _rating!
                      ? Icons.star
                      : Icons.star_border,
                ),
                onPressed: _saving ? null : () => _rate(i),
              ),
          ],
        ),
        if (_saving) const Text('Menyimpan ke Passport...'),
        if (_error != null) Text('$_error Pilih rating untuk mencoba lagi.'),
        if (_rating != null && !_saving && _error == null) ...[
          const Text('Tersimpan di Passport'),
          const SizedBox(height: 16),
          if (widget.fromQuest)
            FilledButton(
              onPressed: () => context.pop(),
              child: const Text('Kembali ke Tri Quest'),
            )
          else if (_l.linkedActivityId != null)
            FilledButton(
              onPressed: () =>
                  context.push('/activities/${_l.linkedActivityId}'),
              child: const Text('Pesan sesi offline'),
            )
          else
            FilledButton(
              onPressed: () => context.go('/explore'),
              child: const Text('Jelajah kegiatan'),
            ),
          if (!widget.fromQuest) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => context.go('/trial'),
              child: const Text('Coba kelas lain'),
            ),
            TextButton(
              onPressed: () => context.push('/persona'),
              child: const Text('Kenali persona kampusmu'),
            ),
          ],
        ],
      ],
    );
  }
}

class _TriSays extends StatelessWidget {
  const _TriSays(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      PixelSprite(Sprites.triIdle, pixel: 2),
      const SizedBox(width: 8),
      Expanded(child: SpeechBubble(child: Text(text))),
    ],
  );
}

class _Choice extends StatefulWidget {
  const _Choice(this.step, {required this.onAnswer});
  final ChoiceStep step;
  final ValueChanged<String?> onAnswer;

  @override
  State<_Choice> createState() => _ChoiceState();
}

class _ChoiceState extends State<_Choice> {
  String? _picked;

  @override
  Widget build(BuildContext context) {
    final s = widget.step;
    final popular = s.options.where((o) => o.id == s.answer).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(s.prompt, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final o in s.options)
              SoftCard(
                onTap: () {
                  setState(() => _picked = o.id);
                  widget.onAnswer(null);
                },
                borderColor: _picked == o.id
                    ? Theme.of(context).colorScheme.primary
                    : null,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (o.mock != null) ...[
                      UiMock(o.mock!),
                      const SizedBox(height: 6),
                    ],
                    Text(o.label),
                  ],
                ),
              ),
          ],
        ),
        if (_picked != null) ...[
          const SizedBox(height: 12),
          if (popular != null) Text('Saran kami, pilih “${popular.label}”'),
          Text(s.explain),
        ],
      ],
    );
  }
}

class _Scenario extends StatefulWidget {
  const _Scenario(this.step, {required this.onAnswer});
  final ScenarioStep step;
  final ValueChanged<String?> onAnswer;

  @override
  State<_Scenario> createState() => _ScenarioState();
}

class _ScenarioState extends State<_Scenario> {
  String? _picked;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(widget.step.text, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 12),
      for (final o in widget.step.options)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: ChoiceChip(
            label: Text(o.label),
            selected: _picked == o.id,
            // Hanya pilihan pertama yang dicatat sebagai sinyal agar tidak dobel.
            onSelected: _picked != null
                ? null
                : (_) {
                    setState(() => _picked = o.id);
                    widget.onAnswer(o.signal);
                  },
          ),
        ),
      if (_picked != null)
        const Text('Dicatat! Tidak ada jawaban benar atau salah di sini.'),
    ],
  );
}

class _FixCode extends StatefulWidget {
  const _FixCode(this.step, {required this.onFixed});
  final FixCodeStep step;
  final ValueChanged<String?> onFixed;

  @override
  State<_FixCode> createState() => _FixCodeState();
}

class _FixCodeState extends State<_FixCode> {
  int? _tapped;

  @override
  Widget build(BuildContext context) {
    final s = widget.step;
    final found = _tapped == s.bugLine;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(s.prompt, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        for (var i = 0; i < s.lines.length; i++)
          ListTile(
            dense: true,
            leading: Text('${i + 1}'),
            title: Text(
              s.lines[i],
              style: const TextStyle(fontFamily: 'monospace'),
            ),
            selected: _tapped == i,
            onTap: found
                ? null
                : () {
                    setState(() => _tapped = i);
                    if (i == s.bugLine) widget.onFixed(null);
                  },
          ),
        if (_tapped != null)
          Text(found ? s.explain : 'Belum, coba baris lain.'),
      ],
    );
  }
}

class _Predict extends StatefulWidget {
  const _Predict(this.step, {required this.onAnswer});
  final PredictStep step;
  final ValueChanged<String?> onAnswer;

  @override
  State<_Predict> createState() => _PredictState();
}

class _PredictState extends State<_Predict> {
  int? _picked;

  @override
  Widget build(BuildContext context) {
    final s = widget.step;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(s.prompt, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: Text(
            s.code.join('\n'),
            style: const TextStyle(fontFamily: 'monospace'),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            for (var i = 0; i < s.options.length; i++)
              ChoiceChip(
                label: Text(s.options[i]),
                selected: _picked == i,
                onSelected: _picked != null
                    ? null
                    : (_) {
                        setState(() => _picked = i);
                        widget.onAnswer(null);
                      },
              ),
          ],
        ),
        if (_picked != null) ...[
          const SizedBox(height: 12),
          Text(
            _picked == s.answer
                ? 'Tepat!'
                : 'Hampir! Jawabannya ${s.options[s.answer]}.',
          ),
          Text(s.explain),
        ],
      ],
    );
  }
}
