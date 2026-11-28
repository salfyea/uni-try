import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/core/state/async_state.dart';
import 'package:unitry/data/catalog_repository.dart';
import 'package:unitry/features/explore/explore_controller.dart';
import 'package:unitry/models/activity.dart';
import 'package:unitry/models/enums.dart';
import 'package:unitry/models/oprec.dart';
import 'package:unitry/models/organizer.dart';

class _CountingCatalog implements CatalogRepository {
  final queries = <String?>[];

  @override
  Future<List<Activity>> activities({
    ActivityKind? kind,
    String? q,
    String? tag,
    ActivityLevel? level,
    Campus? campus,
  }) async {
    queries.add(q);
    return [];
  }

  @override
  Future<Activity> activity(int id) => throw UnimplementedError();
  @override
  Future<Organizer> organizer(int id) => throw UnimplementedError();
  @override
  Future<void> logView(int activityId) async {}
  @override
  Future<void> report(int activityId, String reason) async {}
  @override
  Future<List<OprecItem>> openRecruitments() async => [];
}

void main() {
  test('typing quickly sends one search after the pause', () {
    fakeAsync((async) {
      final repo = _CountingCatalog();
      final c = ExploreController(repo, campus: Campus.ganesha);
      async.flushMicrotasks();
      repo.queries.clear();

      for (final text in ['l', 'la', 'lar', 'lari']) {
        c.search(text);
        async.elapse(const Duration(milliseconds: 100));
      }
      expect(repo.queries, isEmpty);

      async.elapse(const Duration(milliseconds: 300));
      expect(repo.queries, ['lari']);
    });
  });

  test('changing a filter reloads at once', () {
    fakeAsync((async) {
      final repo = _CountingCatalog();
      final c = ExploreController(repo, campus: Campus.ganesha);
      async.flushMicrotasks();
      c.setKind(ActivityKind.meetup);
      async.flushMicrotasks();
      expect(repo.queries, hasLength(2));
      expect(c.kind, ActivityKind.meetup);
    });
  });

  test('a slow older response does not overwrite a newer one', () {
    fakeAsync((async) {
      final repo = _ControlledCatalog();
      final c = ExploreController(repo, campus: Campus.ganesha);
      c.setKind(ActivityKind.meetup);
      async.flushMicrotasks();

      repo.pending[1].complete([]);
      async.flushMicrotasks();
      repo.pending[0].complete([_dummy]);
      async.flushMicrotasks();

      expect((c.state as AsyncData<List<Activity>>).value, isEmpty);
    });
  });
}

final _dummy = Activity.fromJson({
  'id': 9,
  'provider': {'id': 1, 'name': 'x', 'type': 'ukm'},
  'kind': 'sprint',
  'title': 't',
  'description': '',
  'expectations': '',
  'requirements': '',
  'level': 'all',
  'duration_min': 30,
  'tags': [],
  'cost': 0,
  'bring_items': '',
  'dress_code': '',
});

class _ControlledCatalog extends _CountingCatalog {
  final pending = <Completer<List<Activity>>>[];

  @override
  Future<List<Activity>> activities({
    ActivityKind? kind,
    String? q,
    String? tag,
    ActivityLevel? level,
    Campus? campus,
  }) {
    final c = Completer<List<Activity>>();
    pending.add(c);
    return c.future;
  }
}
