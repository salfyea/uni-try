import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/features/trial/tri_code_engine.dart';
import 'package:unitry/models/trial_lesson.dart';

void main() {
  test('walking straight reaches the flag', () {
    final run = runTriCode(['S.F'], ['maju', 'maju']);
    expect(run.won, isTrue);
    expect(run.trace, [(0, 0), (0, 1), (0, 2)]);
  });

  test('turning right faces down from the start', () {
    expect(runTriCode(['S.', '.F'], ['maju', 'kanan', 'maju']).won, isTrue);
    expect(runTriCode(['S#', 'F.'], ['kanan', 'maju']).won, isTrue);
    expect(
      runTriCode(['.F', 'S.'], ['kiri', 'maju', 'kanan', 'maju']).won,
      isTrue,
    );
  });

  test('a wall stops Tri with an explanation', () {
    final run = runTriCode(['S#F'], ['maju', 'maju']);
    expect(run.won, isFalse);
    expect(run.reason, 'Tri menabrak dinding');
    expect(run.trace, [(0, 0)]);
  });

  test('leaving the map stops Tri', () {
    final run = runTriCode(['FS'], ['maju']);
    expect((run.won, run.reason), (false, 'Tri keluar dari peta'));
  });

  test('ending early is not a win', () {
    expect(runTriCode(['S..F'], ['maju']).reason, 'Tri belum sampai bendera');
  });

  group('frames for the animation', () {
    test('turns are their own frames and keep the heading', () {
      final run = runTriCode(['S.', '.F'], ['maju', 'kanan', 'maju']);
      expect(run.frames.map((f) => (f.cell, f.heading, f.block)), [
        ((0, 0), 0, -1),
        ((0, 1), 0, 0),
        ((0, 1), 1, 1),
        ((1, 1), 1, 2),
      ]);
    });

    test('ulangi3 points every repeat at the block it repeats', () {
      final run = runTriCode(['S...F'], ['ulangi3', 'maju']);
      expect(run.frames.skip(1).map((f) => f.block), [1, 1, 1]);
    });

    test('a bump is the last frame and stays on the same cell', () {
      final run = runTriCode(['S#F'], ['maju', 'maju']);
      expect(run.frames.last.bump, isTrue);
      expect(run.frames.last.cell, (0, 0));
      expect(run.frames.last.block, 0);
    });
  });

  test('ulangi3 repeats the next block three times', () {
    expect(runTriCode(['S...F'], ['ulangi3', 'maju', 'maju']).won, isTrue);
    expect(runTriCode(['S..F'], ['maju', 'ulangi3']).won, isFalse);
  });

  test('step budget stops runaway programs', () {
    final program = List.filled(20, 'kanan');
    final run = runTriCode(['S.F'], program, maxSteps: 10);
    expect((run.won, run.reason), (false, 'Langkah Tri habis'));
  });

  test('a grid without start or flag is rejected', () {
    expect(() => runTriCode(['..F'], ['maju']), throwsFormatException);
    expect(() => runTriCode(['S..'], ['maju']), throwsFormatException);
  });

  test('every bundled Tri Code level is solvable within its block limit', () {
    final lessons = [
      for (final j in jsonDecode(
        File('assets/trial/lessons.json').readAsStringSync(),
      ) as List)
        TrialLesson.fromJson(j as Map<String, dynamic>),
    ];
    final levels = lessons
        .expand((l) => l.steps)
        .whereType<BlocksStep>()
        .toList();
    expect(levels, hasLength(4));
    for (final b in levels) {
      expect(
        b.solution.length,
        lessThanOrEqualTo(b.maxBlocks),
        reason: '${b.grid}',
      );
      expect(b.solution.every(b.allowed.contains), isTrue, reason: '${b.grid}');
      expect(runTriCode(b.grid, b.solution).won, isTrue, reason: '${b.grid}');
    }
  });
}
