import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/core/api/api_exception.dart';
import 'package:unitry/core/storage/local_store.dart';
import 'package:unitry/data/trial_repository.dart';
import 'package:unitry/models/trial_lesson.dart';

TrialAttempt attempt(int lesson, int rating) => TrialAttempt(
  lessonId: lesson,
  finishedAt: DateTime.utc(2026, 12, 1),
  rating: rating,
  signals: const ['eksperimen'],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('lessons come from the bundled asset', () async {
    final repo = LocalTrialRepository(rootBundle, MemoryLocalStore());
    expect((await repo.lessons()).map((l) => l.slug), contains('logika-robot'));
    expect((await repo.lesson(2)).title, startsWith('Logika robot'));
  });

  test('an unknown lesson is a 404', () async {
    final repo = LocalTrialRepository(rootBundle, MemoryLocalStore());
    await expectLater(
      repo.lesson(99),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 404)),
    );
  });

  test('saving again replaces the attempt and survives a restart', () async {
    final local = MemoryLocalStore();
    await LocalTrialRepository(rootBundle, local).saveAttempt(attempt(2, 3));
    await LocalTrialRepository(rootBundle, local).saveAttempt(attempt(2, 5));
    await LocalTrialRepository(rootBundle, local).saveAttempt(attempt(1, 4));

    final attempts = await LocalTrialRepository(rootBundle, local).attempts();
    expect(attempts.map((a) => (a.lessonId, a.rating)), [(2, 5), (1, 4)]);
  });
}
