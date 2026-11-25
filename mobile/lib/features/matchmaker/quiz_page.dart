import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/widgets/async_view.dart';
import '../../models/enums.dart';
import '../../models/profile.dart';
import '../../models/tag.dart';
import 'profile_controller.dart';

const _weekdays = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
const _durations = [30, 45, 60, 90, 120];
const _levelLabels = {
  ExperienceLevel.beginner: 'Pemula',
  ExperienceLevel.intermediate: 'Pernah mencoba',
  ExperienceLevel.advanced: 'Berpengalaman',
};
const _campusLabels = {
  Campus.ganesha: 'Ganesha',
  Campus.jatinangor: 'Jatinangor',
  Campus.cirebon: 'Cirebon',
};
const _formatLabels = {
  FormatPref.smallGroup: 'Kelompok kecil',
  FormatPref.largeGroup: 'Kelompok besar',
  FormatPref.offline: 'Tatap muka',
  FormatPref.online: 'Online',
};

/// Kuis Matchmaker 5 langkah (M03). Juga dipakai untuk mengubah preferensi.
class QuizPage extends StatefulWidget {
  const QuizPage({super.key});

  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  int _step = 0;
  final _interests = <String>[];
  final _goals = <String>[];
  ExperienceLevel _level = ExperienceLevel.beginner;
  Campus _campus = Campus.ganesha;
  final _slots = <Slot>[];
  final _formats = <FormatPref>[];
  int _duration = 60;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final controller = context.read<ProfileController>();
    final current = controller.profile;
    if (current != null) {
      _interests.addAll(current.interests);
      _goals.addAll(current.goals);
      _level = current.experienceLevel;
      _campus = current.campus;
      _slots.addAll(current.slots);
      _formats.addAll(current.formatPrefs);
      _duration = current.maxDurationMin;
    }
    controller.ensureTags();
  }

  bool get _stepValid => switch (_step) {
    0 => _interests.isNotEmpty,
    3 => _slots.isNotEmpty,
    _ => true,
  };

  Future<void> _finish() async {
    setState(() => _saving = true);
    final ok = await context.read<ProfileController>().save(
      Profile(
        interests: List.of(_interests),
        goals: List.of(_goals),
        experienceLevel: _level,
        campus: _campus,
        maxDurationMin: _duration,
        formatPrefs: List.of(_formats),
        slots: List.of(_slots),
      ),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      context.go('/recommendations');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal menyimpan, coba lagi.')),
      );
    }
  }

  void _toggle<T>(List<T> list, T value) => setState(
    () => list.contains(value) ? list.remove(value) : list.add(value),
  );

  Widget _chips<T>(
    Iterable<T> values,
    String Function(T) label,
    List<T> selected,
  ) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final v in values)
        FilterChip(
          label: Text(label(v)),
          selected: selected.contains(v),
          onSelected: (_) => _toggle(selected, v),
        ),
    ],
  );

  Widget _choice<T>(
    Map<T, String> options,
    T value,
    ValueChanged<T> onChanged,
  ) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final e in options.entries)
        ChoiceChip(
          label: Text(e.value),
          selected: e.key == value,
          onSelected: (_) => setState(() => onChanged(e.key)),
        ),
    ],
  );

  List<Widget> _stepBody(List<Tag> tags) {
    Iterable<String> slugs(TagKind kind) =>
        tags.where((t) => t.kind == kind).map((t) => t.slug);
    String labelOf(String slug) => tags.firstWhere((t) => t.slug == slug).label;
    return switch (_step) {
      0 => [
        const Text('Kamu tertarik dengan apa?'),
        _chips(slugs(TagKind.interest), labelOf, _interests),
      ],
      1 => [
        const Text('Apa yang ingin kamu dapatkan? (boleh dilewati)'),
        _chips(slugs(TagKind.goal), labelOf, _goals),
      ],
      2 => [
        const Text('Seberapa berpengalaman kamu?'),
        _choice(_levelLabels, _level, (v) => _level = v),
      ],
      3 => [
        const Text('Kampus'),
        _choice(_campusLabels, _campus, (v) => _campus = v),
        const SizedBox(height: 16),
        const Text('Kapan kamu biasanya kosong? Pilih minimal satu.'),
        for (var d = 0; d < 7; d++)
          _chips(
            [for (final p in PartOfDay.values) Slot(weekday: d, part: p)],
            (s) => '${_weekdays[s.weekday]} · ${s.part.wire}',
            _slots,
          ),
      ],
      _ => [
        const Text('Format yang kamu suka (boleh dilewati)'),
        _chips(FormatPref.values, (f) => _formatLabels[f]!, _formats),
        const SizedBox(height: 16),
        const Text('Durasi maksimal'),
        _choice(
          {for (final m in _durations) m: '$m menit'},
          _duration,
          (v) => _duration = v,
        ),
      ],
    };
  }

  @override
  Widget build(BuildContext context) {
    final tags = context.watch<ProfileController>().tags;
    final last = _step == 4;
    return Scaffold(
      appBar: AppBar(title: Text('Matchmaker ${_step + 1}/5')),
      body: AsyncView(
        state: tags,
        onRetry: context.read<ProfileController>().loadTags,
        builder: (List<Tag> t) => ListView(
          padding: const EdgeInsets.all(24),
          children: [
            for (final w in _stepBody(t))
              Padding(padding: const EdgeInsets.only(bottom: 8), child: w),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              if (_step > 0)
                Expanded(
                  child: OutlinedButton(
                    key: const Key('back'),
                    onPressed: () => setState(() => _step--),
                    child: const Text('Kembali'),
                  ),
                ),
              if (_step > 0) const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  key: const Key('next'),
                  onPressed: !_stepValid || _saving
                      ? null
                      : last
                      ? _finish
                      : () => setState(() => _step++),
                  child: Text(last ? 'Selesai' : 'Lanjut'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
