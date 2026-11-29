import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/models/trial_lesson.dart';

List<TrialLesson> bundled() => [
  for (final j in jsonDecode(
    File('assets/trial/lessons.json').readAsStringSync(),
  ) as List)
    TrialLesson.fromJson(j as Map<String, dynamic>),
];

void main() {
  test('bundled lessons cover the four pilot topics', () {
    final lessons = bundled();
    expect(lessons.map((l) => l.tags.first), [
      'desain',
      'robotika',
      'ai',
      'seni',
    ]);
    expect(lessons.map((l) => l.id).toSet(), hasLength(4));
    for (final l in lessons) {
      expect(l.steps, isNotEmpty, reason: l.slug);
      expect(l.steps.last, isA<ReflectStep>(), reason: l.slug);
    }
  });

  test('step json maps to typed steps', () {
    final steps = [
      {'type': 'info', 'text': 'Halo'},
      {
        'type': 'choice',
        'prompt': 'Pilih',
        'options': [
          {'id': 'a', 'label': 'A', 'mock': 'clean'},
        ],
        'answer': 'a',
        'explain': 'Karena',
      },
      {
        'type': 'scenario',
        'text': 'Kamu akan',
        'options': [
          {'id': 'a', 'label': 'Rencana', 'signal': 'terstruktur'},
        ],
      },
      {
        'type': 'blocks',
        'grid': ['SF'],
        'allowed': ['maju'],
        'max_blocks': 2,
        'solution': ['maju'],
      },
      {
        'type': 'fix_code',
        'prompt': 'Baris salah?',
        'lines': ['maju', 'kiri'],
        'bug_line': 1,
        'explain': 'Harusnya kanan',
      },
      {
        'type': 'predict',
        'prompt': 'Hasil?',
        'code': ['x = 1'],
        'options': ['1', '2'],
        'answer': 0,
        'explain': 'x bernilai 1',
      },
      {'type': 'reflect', 'prompt': 'Seru?'},
    ].map(TrialStep.fromJson).toList();

    expect(steps.map((s) => s.runtimeType.toString()), [
      'InfoStep',
      'ChoiceStep',
      'ScenarioStep',
      'BlocksStep',
      'FixCodeStep',
      'PredictStep',
      'ReflectStep',
    ]);
    expect((steps[1] as ChoiceStep).options.single.mock, 'clean');
    expect((steps[2] as ScenarioStep).options.single.signal, 'terstruktur');
    expect((steps[3] as BlocksStep).maxBlocks, 2);
  });

  test('stages are optional and unknown kinds fall back to the plain step', () {
    Map<String, dynamic> step(String kind) => {
      'type': 'info',
      'text': 'Halo',
      'label': 'Masalah',
      'stage': {'kind': kind, 'title': 'J', 'task': 'T', 'tip': 'P'},
    };
    expect(TrialStep.fromJson(step('sun')).stage!.kind, StageKind.sun);
    expect(TrialStep.fromJson(step('hologram')).stage, isNull);
    expect(bundled().first.steps.map((s) => s.stage?.kind).nonNulls, [
      StageKind.problem,
      StageKind.declutter,
      StageKind.focus,
      StageKind.contrast,
      StageKind.sun,
      StageKind.recap,
    ]);
  });

  test('unknown step type is rejected', () {
    expect(() => TrialStep.fromJson({'type': 'video'}), throwsFormatException);
  });

  test('attempt round-trips through json', () {
    final a = TrialAttempt(
      lessonId: 2,
      finishedAt: DateTime.utc(2026, 12, 1, 9),
      rating: 4,
      signals: const ['terstruktur'],
    );
    final back = TrialAttempt.fromJson(a.toJson());
    expect((back.lessonId, back.finishedAt, back.rating), (2, a.finishedAt, 4));
    expect(back.signals, ['terstruktur']);
  });
}
