import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:unitry/app.dart';
import 'package:unitry/core/api/api_client.dart';
import 'package:unitry/models/trial_lesson.dart';

// The runner supplies a fresh loopback Flask database with the pilot lessons.
void main() {
  test('real trial completion feeds passport, progress and path', () async {
    final port = int.parse(Platform.environment['UNITRY_TRIAL_TEST_PORT']!);
    final client = http.Client();
    addTearDown(client.close);
    final repos = httpRepositories(
      ApiClient(
        baseUrl: Uri.http('127.0.0.1:$port', '/'),
        client: client,
        readToken: () async => 'student',
      ),
    );
    final catalog = await repos.trials.lessons();
    expect(catalog.length, 4);
    for (final item in catalog) {
      expect((await repos.trials.lesson(item.id)).steps, isNotEmpty);
    }
    final lesson = catalog.first;
    for (final rating in [3, 5]) {
      await repos.trials.saveAttempt(
        TrialAttempt(
          lessonId: lesson.id,
          rating: rating,
          finishedAt: DateTime.now(),
          signals: const ['eksperimen', 'eksperimen'],
          note: 'Catatan privat',
        ),
      );
    }
    expect((await repos.trials.attempts()).single.rating, 5);
    expect(await repos.trials.stampTitles(), [lesson.title]);
    expect(await repos.passport.stamps(), isEmpty);
    expect(
      (await repos.paths.refresh(await repos.trials.pathInputs())).trials,
      1,
    );
  }, skip: !Platform.environment.containsKey('UNITRY_TRIAL_TEST_PORT'));
}
