import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:unitry/core/api/api_client.dart';
import 'package:unitry/core/storage/local_store.dart';
import 'package:unitry/data/path_repository.dart';
import 'package:unitry/models/path_plan.dart';

import '../support/test_store.dart';

void main() {
  late Map<String, dynamic> rich;
  setUpAll(
    () async => rich = jsonDecode(
      await DiskBundle().loadString('assets/mock/path.json'),
    ),
  );

  test('plan parses stages, reliability and states', () {
    final p = PathPlan.fromJson(rich);
    expect(p.stages.map((s) => s.stage), ['now', 'semester', 'year']);
    expect(p.stages[1].steps.first.verified, isTrue);
    expect(p.stages[1].steps.last.verified, isFalse);
    expect(p.isStartHere, isFalse);
    expect(p.fromCache, isFalse);
  });

  group('http', () {
    late http.Request sent;
    late MemoryLocalStore local;
    setUp(() => local = MemoryLocalStore());

    HttpPathRepository repo(MockClientHandler handler) => HttpPathRepository(
      ApiClient(
        baseUrl: Uri.parse('https://api.test'),
        client: MockClient(handler),
        readToken: () async => 't',
      ),
      local,
    );

    test('refresh sends trial summaries and caches the plan', () async {
      final r = repo((req) async {
        sent = req;
        return http.Response(jsonEncode(rich), 200);
      });
      await r.refresh(const [
        TrialSummary(lessonId: 2, tags: ['robotika'], rating: 5),
      ]);
      expect(sent.url.path, '/api/me/path/refresh');
      expect(jsonDecode(sent.body), {
        'trials': [
          {
            'lesson_id': 2,
            'tags': ['robotika'],
            'rating': 5,
          },
        ],
      });
      expect(await local.readJson('path_cache'), isNotNull);
    });

    test(
      'without a network the last plan comes back from the device',
      () async {
        await repo((_) async => http.Response(jsonEncode(rich), 200)).current();
        final offline = await repo(
          (_) async => throw http.ClientException('offline'),
        ).current();
        expect(offline!.fromCache, isTrue);
        expect(offline.focus, 'robotika');
      },
    );

    test('step state uses PUT with the key', () async {
      await repo((req) async {
        sent = req;
        return http.Response('', 204);
      }).setState('u-org-1', PathStepState.saved);
      expect(
        (sent.method, sent.url.path),
        ('PUT', '/api/me/path/steps/u-org-1'),
      );
      expect(jsonDecode(sent.body), {'state': 'saved'});
    });
  });

  test(
    'fake starts new users with "Mulai dari sini" and remembers states',
    () async {
      final fake = FakePathRepository(DiskBundle());
      final empty = await fake.refresh(const []);
      expect(empty.isStartHere, isTrue);
      final full = await fake.refresh(const [
        TrialSummary(lessonId: 2, tags: ['robotika'], rating: 4),
      ]);
      expect(full.isStartHere, isFalse);
      await fake.setState('u-org-1', PathStepState.done);
      final again = await fake.current();
      expect(again!.stages[1].steps.first.state, PathStepState.done);
    },
  );
}
