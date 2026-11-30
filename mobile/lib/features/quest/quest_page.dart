import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/state/async_state.dart';
import '../../core/storage/local_store.dart';
import '../../models/enums.dart';
import '../../models/persona.dart';
import '../../models/profile.dart';
import '../../models/tag.dart';
import '../../models/trial_lesson.dart';
import '../../ui/confetti.dart';
import '../../ui/palette.dart';
import '../../ui/pixel_art.dart';
import '../../ui/sprites.dart';
import '../../ui/widgets.dart';
import '../avatar/avatar_editor.dart';
import '../explore/labels.dart';
import '../matchmaker/profile_controller.dart';
import '../matchmaker/quiz_page.dart';
import '../persona/persona_card.dart';
import 'quest_controller.dart';

/// Tri Quest: pintu depan pengguna baru. `deep` = "Perdalam persona" dari Profil.
class QuestPage extends StatelessWidget {
  const QuestPage({super.key, this.depth = PersonaDepth.quick});
  final PersonaDepth depth;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => QuestController(
      repos: context.read<Repositories>(),
      profile: context.read<ProfileController>(),
      local: context.read<LocalStore>(),
      depth: depth,
    )..restore(),
    child: Consumer<QuestController>(
      builder: (context, c, _) => _QuestScaffold(c),
    ),
  );
}

class _QuestScaffold extends StatelessWidget {
  const _QuestScaffold(this.c);
  final QuestController c;

  bool get _hasNext => const {
    QuestStep.greet,
    QuestStep.bubbles,
    QuestStep.logistics,
  }.contains(c.step);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        c.depth == PersonaDepth.deep ? 'Perdalam persona' : 'Tri Quest',
      ),
      actions: [
        if (c.depth == PersonaDepth.quick &&
            c.step.index < QuestStep.thinking.index)
          TextButton(
            onPressed: () => context.go('/quiz'),
            child: const Text('Lewati dulu'),
          ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _QuestProgress(step: c.step),
        const SizedBox(height: 16),
        if (c.error != null &&
            c.step != QuestStep.thinking &&
            c.step != QuestStep.cards) ...[
          Text(c.error!),
          const SizedBox(height: 8),
        ],
        _body(context),
      ],
    ),
    bottomNavigationBar: _hasNext
        ? SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton(
                key: const Key('quest-next'),
                onPressed: c.canContinue ? c.next : null,
                child: const Text('Lanjut'),
              ),
            ),
          )
        : null,
  );

  Widget _body(BuildContext context) => switch (c.step) {
    QuestStep.greet => _Greet(c),
    QuestStep.bubbles => _Bubbles(c),
    QuestStep.tryIt => _TryIt(c),
    QuestStep.cards => _Cards(c),
    QuestStep.logistics => _Logistics(c),
    QuestStep.consent => _Consent(c),
    QuestStep.thinking => _Thinking(c),
    QuestStep.reveal => _Reveal(c),
  };
}

/// Tri berjalan di sepanjang bilah kemajuan; di ujungnya ada bendera. Setiap langkah diberi
/// nama supaya pengguna tahu masih berapa jauh.
class _QuestProgress extends StatelessWidget {
  const _QuestProgress({required this.step});
  final QuestStep step;

  static const _labels = {
    QuestStep.greet: 'Kenalan',
    QuestStep.bubbles: 'Minat',
    QuestStep.tryIt: 'Coba dulu',
    QuestStep.cards: 'Gaya',
    QuestStep.logistics: 'Jadwal',
    QuestStep.consent: 'Izin AI',
    QuestStep.thinking: 'Berpikir',
    QuestStep.reveal: 'Persona',
  };

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    final value = step.index / QuestStep.reveal.index;
    final done = step == QuestStep.reveal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (_, box) {
            const sprite = 16 * 2.0;
            final left = (box.maxWidth - sprite) * value;
            return SizedBox(
              height: sprite + 8,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: PixelBar(value: value, segments: 16),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 12,
                    child: PixelSprite(Sprites.flag, pixel: 1.5),
                  ),
                  AnimatedPositioned(
                    duration: PixelMotion.of(context)
                        ? const Duration(milliseconds: 420)
                        : Duration.zero,
                    curve: Curves.easeOutCubic,
                    left: left,
                    bottom: 10,
                    child: PixelSprite(
                      done ? Sprites.triHappy : Sprites.triIdle,
                      pixel: 2,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Eyebrow(_labels[step]!),
            const Spacer(),
            Text(
              'Langkah ${step.index + 1} dari ${QuestStep.values.length}',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: h.muted),
            ),
          ],
        ),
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

class _Greet extends StatelessWidget {
  const _Greet(this.c);
  final QuestController c;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _TriSays(
        'Hai! Aku Tri. Kita kenalan sebentar, sekitar tiga menit. Panggil kamu siapa?',
      ),
      const SizedBox(height: 16),
      TextFormField(
        key: const Key('quest-nickname'),
        initialValue: c.nickname,
        maxLength: 30,
        onChanged: c.setNickname,
        decoration: const InputDecoration(labelText: 'Nama panggilan'),
      ),
      TextButton.icon(
        onPressed: () => showAvatarEditor(context),
        icon: const Icon(Icons.face_outlined),
        label: const Text('Atur avatar'),
      ),
    ],
  );
}

class _Bubbles extends StatefulWidget {
  const _Bubbles(this.c);
  final QuestController c;

  @override
  State<_Bubbles> createState() => _BubblesState();
}

class _BubblesState extends State<_Bubbles> {
  @override
  void initState() {
    super.initState();
    context.read<ProfileController>().ensureTags();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final tags = switch (context.watch<ProfileController>().tags) {
      AsyncData(:final value) => value,
      _ => const <Tag>[],
    };
    Widget chips(
      TagKind kind,
      List<String> chosen,
      void Function(String) toggle,
    ) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final t in tags.where((t) => t.kind == kind))
          _Float(
            child: FilterChip(
              label: Text(t.label),
              selected: chosen.contains(t.slug),
              onSelected: (_) => toggle(t.slug),
            ),
          ),
      ],
    );
    final picked = tags
        .where((t) => c.interests.contains(t.slug))
        .map((t) => t.label);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _TriSays(
          picked.isEmpty
              ? 'Ketuk gelembung yang bikin kamu penasaran, ${c.nickname}. Maksimal $maxInterests.'
              : 'Wah, ${picked.join(', ')}! Seru.',
        ),
        const SizedBox(height: 12),
        chips(TagKind.interest, c.interests, c.toggleInterest),
        const SizedBox(height: 20),
        Text(
          'Apa yang ingin kamu dapatkan? Pilih 1 sampai $maxGoals.',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        chips(TagKind.goal, c.goals, c.toggleGoal),
      ],
    );
  }
}

/// Gelembung melayang pelan; diam bila pengguna memilih "kurangi gerakan".
class _Float extends StatefulWidget {
  const _Float({required this.child});
  final Widget child;

  @override
  State<_Float> createState() => _FloatState();
}

class _FloatState extends State<_Float> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 1400 + identityHashCode(this) % 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    PixelMotion.of(context) ? _a.repeat(reverse: true) : _a.stop();
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _a,
    builder: (_, child) =>
        Transform.translate(offset: Offset(0, -3 * _a.value), child: child),
    child: widget.child,
  );
}

class _TryIt extends StatelessWidget {
  const _TryIt(this.c);
  final QuestController c;

  @override
  Widget build(BuildContext context) => FutureBuilder<List<TrialLesson>>(
    future: context.read<Repositories>().trials.lessons().catchError(
      (_) => <TrialLesson>[],
    ),
    builder: (context, snapshot) {
      final lesson = (snapshot.data ?? const <TrialLesson>[])
          .where(
            (l) => c.interests.isNotEmpty && l.tags.contains(c.interests.first),
          )
          .firstOrNull;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _TriSays(
            lesson == null
                ? 'Belum ada kelas singkat untuk minatmu. Kita lanjut saja!'
                : 'Mau coba sebentar? Tidak ada nilai, cuma buat merasakan.',
          ),
          const SizedBox(height: 16),
          if (lesson != null)
            FilledButton(
              onPressed: () async {
                await context.push('/trial/${lesson.id}?from=quest');
                await c.next();
              },
              child: Text('Coba kelas ${lesson.title}'),
            ),
          TextButton(
            onPressed: c.next,
            child: Text(lesson == null ? 'Lanjut' : 'Lewati langkah ini'),
          ),
        ],
      );
    },
  );
}

class _Cards extends StatelessWidget {
  const _Cards(this.c);
  final QuestController c;

  @override
  Widget build(BuildContext context) {
    if (c.questions == null && c.error != null) {
      return Column(
        children: [
          Text(c.error!),
          FilledButton(
            onPressed: c.loadQuestions,
            child: const Text('Coba lagi'),
          ),
        ],
      );
    }
    if (c.scenarios.isEmpty || c.card >= c.scenarios.length) {
      return const Center(child: PixelLoader());
    }
    final s = c.scenarios[c.card];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Kartu ${c.card + 1} dari ${c.scenarios.length}',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 8),
        const _TriSays(
          'Tidak ada jawaban benar atau salah. Pilih yang paling kamu banget.',
        ),
        const SizedBox(height: 12),
        SoftCard(
          child: Text(s.text, style: Theme.of(context).textTheme.titleMedium),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < s.options.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton(
              key: Key('card-option-$i'),
              onPressed: () => c.answer(s.options[i].signal),
              child: Text(s.options[i].label),
            ),
          ),
        if (c.depth == PersonaDepth.deep && c.card == c.scenarios.length - 1)
          _OpenQuestions(c),
      ],
    );
  }
}

/// Versi dalam: dua sampai tiga pertanyaan terbuka, maksimal 280 karakter, opsional.
class _OpenQuestions extends StatelessWidget {
  const _OpenQuestions(this.c);
  final QuestController c;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (id, prompt)
          in c.questions?.open ?? const <(String, String)>[])
        TextField(
          maxLength: 280,
          onChanged: (v) =>
              v.trim().isEmpty ? c.open.remove(id) : c.open[id] = v.trim(),
          decoration: InputDecoration(labelText: '$prompt (opsional)'),
        ),
    ],
  );
}

class _Logistics extends StatelessWidget {
  const _Logistics(this.c);
  final QuestController c;

  Widget _choices<T>(
    Map<T, String> options,
    bool Function(T) selected,
    void Function(T) tap,
  ) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final e in options.entries)
        ChoiceChip(
          label: Text(e.value),
          selected: selected(e.key),
          onSelected: (_) => c.pick(() => tap(e.key)),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final (title, body) = switch (c.logistics) {
      0 => (
        'Kamu kuliah di kampus mana?',
        _choices(campusLabels, (v) => v == c.campus, (v) => c.campus = v),
      ),
      1 => (
        'Seberapa berpengalaman kamu?',
        _choices(experienceLabels, (v) => v == c.level, (v) => c.level = v),
      ),
      2 => (
        'Kapan kamu biasanya kosong? Pilih minimal satu.',
        _choices(
          {
            for (var d = 0; d < 7; d++)
              for (final p in PartOfDay.values)
                Slot(weekday: d, part: p): '${weekdayLabels[d]} · ${p.wire}',
          },
          c.slots.contains,
          (v) => c.slots.contains(v) ? c.slots.remove(v) : c.slots.add(v),
        ),
      ),
      3 => (
        'Kegiatan seperti apa yang cocok? (boleh dilewati)',
        _choices(
          formatLabels,
          c.formats.contains,
          (v) => c.formats.contains(v) ? c.formats.remove(v) : c.formats.add(v),
        ),
      ),
      _ => (
        'Berapa lama kamu sanggup ikut satu kegiatan?',
        _choices(
          {for (final m in durationChoices) m: '$m menit'},
          (v) => v == c.duration,
          (v) => c.duration = v,
        ),
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Soal ${c.logistics + 1} dari $logisticsScreens',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 8),
        _TriSays(title),
        const SizedBox(height: 12),
        body,
      ],
    );
  }
}

class _Consent extends StatelessWidget {
  const _Consent(this.c);
  final QuestController c;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _TriSays(
        'Mau aku olah jawabanmu pakai AI supaya persona-nya lebih personal?',
      ),
      const SizedBox(height: 12),
      const Text(
        'Yang dikirim cuma jawaban kartu, minat, dan jawaban terbuka (bila ada).',
      ),
      const Text('Nama, email, dan data akunmu tidak ikut dikirim.'),
      const Text(
        'Kamu bisa menghapus hasilnya kapan saja dari Profil. Tanpa AI, persona tetap dibuat dengan aturan sederhana.',
      ),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: FilledButton.tonal(
              onPressed: () => c.chooseConsent(false),
              child: const Text('Nanti saja'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton.tonal(
              onPressed: () => c.chooseConsent(true),
              child: const Text('Setuju'),
            ),
          ),
        ],
      ),
    ],
  );
}

/// Tri bekerja sambil memberi tahu apa yang sedang dikerjakannya.
class _Thinking extends StatefulWidget {
  const _Thinking(this.c);
  final QuestController c;

  @override
  State<_Thinking> createState() => _ThinkingState();
}

class _ThinkingState extends State<_Thinking> {
  static const _lines = [
    'Tri sedang berpikir...',
    'Membaca pilihan kartumu...',
    'Mencocokkan dengan unit di kampus...',
    'Menyusun persona-mu...',
  ];
  Timer? _timer;
  int _line = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timer?.cancel();
    _timer = PixelMotion.of(context)
        ? Timer.periodic(const Duration(milliseconds: 1800), (_) {
            if (mounted) setState(() => _line = (_line + 1) % _lines.length);
          })
        : null;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    return Column(
      children: [
        if (c.error == null) ...[
          const PixelLoader(),
          const SizedBox(height: 12),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: Text(_lines[_line], key: ValueKey(_line)),
          ),
        ] else ...[
          Text(c.error!),
          const SizedBox(height: 12),
          FilledButton(onPressed: c.think, child: const Text('Coba lagi')),
          TextButton(
            onPressed: () => context.go('/home'),
            child: const Text('Ke Beranda'),
          ),
        ],
      ],
    );
  }
}

class _Reveal extends StatefulWidget {
  const _Reveal(this.c);
  final QuestController c;

  @override
  State<_Reveal> createState() => _RevealState();
}

class _RevealState extends State<_Reveal> {
  final _tags = <String>{};

  @override
  void initState() {
    super.initState();
    // Perayaan kecil begitu persona selesai, setelah layar pertama kali tergambar.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showConfetti(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.c.persona!;
    final deep = widget.c.depth == PersonaDepth.deep;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _TriSays(
          deep
              ? 'Persona-mu sudah diperdalam. Lihat bedanya!'
              : 'Selesai, ${widget.c.nickname}! Ini persona pertamamu.',
        ),
        const SizedBox(height: 12),
        PersonaCard(p),
        if (p.suggestedTags.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            'Pakai di profil?',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          for (final t in p.suggestedTags)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _tags.contains(t),
              title: Text(t),
              onChanged: (v) =>
                  setState(() => v! ? _tags.add(t) : _tags.remove(t)),
            ),
          OutlinedButton(
            onPressed: _tags.isEmpty
                ? null
                : () async {
                    final ok = await widget.c.applyTags(_tags);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? 'Profil diperbarui'
                                : 'Gagal memperbarui profil',
                          ),
                        ),
                      );
                    }
                  },
            child: const Text('Pakai di profil'),
          ),
        ],
        if (!deep && widget.c.recommendations.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            'Rekomendasi pertamamu',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          for (final r in widget.c.recommendations.take(3))
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(r.activity.title),
              subtitle: r.reasons.isEmpty ? null : Text(r.reasons.first),
              onTap: () => context.push('/activities/${r.activity.id}'),
            ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => context.go(deep ? '/persona' : '/home'),
          child: Text(deep ? 'Kembali ke persona' : 'Ke Beranda'),
        ),
      ],
    );
  }
}
