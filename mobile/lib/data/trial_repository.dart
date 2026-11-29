import 'dart:convert';

import 'package:flutter/services.dart';

import '../core/api/api_client.dart';
import '../core/api/api_exception.dart';
import '../core/storage/local_store.dart';
import '../models/json.dart';
import '../models/path_plan.dart';
import '../models/trial_lesson.dart';

abstract class TrialRepository {
  Future<List<TrialLesson>> lessons();
  Future<TrialLesson> lesson(int id);

  /// Satu percobaan terakhir per kelas (idempoten seperti PUT di kontrak).
  Future<void> saveAttempt(TrialAttempt attempt);
  Future<List<TrialAttempt>> attempts();

  Future<List<TrialSummary>> pathInputs() async {
    final (completed, catalog) = await (attempts(), lessons()).wait;
    final tags = {for (final l in catalog) l.id: l.tags};
    return [
      for (final a in completed)
        TrialSummary(
          lessonId: a.lessonId,
          tags: tags[a.lessonId] ?? const [],
          rating: a.rating,
        ),
    ];
  }

  Future<List<String>> stampTitles() async {
    final (completed, catalog) = await (attempts(), lessons()).wait;
    final titles = {for (final lesson in catalog) lesson.id: lesson.title};
    return [for (final a in completed) ?titles[a.lessonId]];
  }
}

class HttpTrialRepository extends TrialRepository {
  HttpTrialRepository(this._api);
  final ApiClient _api;

  // The live path endpoint reads trial history for the authenticated account.
  @override
  Future<List<TrialSummary>> pathInputs() async => const [];

  @override
  Future<List<TrialLesson>> lessons() async => [
    for (final summary in await _api.get('/api/trial-lessons') as List)
      TrialLesson.fromJson({...summary as Json, 'steps': const []}),
  ];

  @override
  Future<TrialLesson> lesson(int id) async =>
      TrialLesson.fromJson(await _api.get('/api/trial-lessons/$id') as Json);

  @override
  Future<void> saveAttempt(TrialAttempt attempt) async {
    final counts = <String, int>{};
    for (final signal in attempt.signals) {
      counts.update(signal, (value) => value + 1, ifAbsent: () => 1);
    }
    await _api.put(
      '/api/trial-lessons/${attempt.lessonId}/attempt',
      body: {'rating': attempt.rating, 'signals': counts, 'note': attempt.note},
    );
  }

  @override
  Future<List<TrialAttempt>> attempts() async => [
    for (final item in await _api.get('/api/me/trial-attempts') as List)
      TrialAttempt.fromJson(item as Json),
  ];

  @override
  Future<List<String>> stampTitles() async => [
    for (final item in await _api.get(
      '/api/me/passport',
      query: {'include': 'trial'},
    ) as List)
      if (item['kind'] == 'trial') item['activity_title'] as String,
  ];
}

/// Versi offline untuk mode mock.
class LocalTrialRepository extends TrialRepository {
  LocalTrialRepository(this._bundle, this._store);

  static const _key = 'trial_attempts';
  final AssetBundle _bundle;
  final LocalStore _store;
  List<TrialLesson>? _lessons;

  @override
  Future<List<TrialLesson>> lessons() async => _lessons ??= [
    for (final j in jsonDecode(
      await _bundle.loadString('assets/trial/lessons.json'),
    ) as List)
      TrialLesson.fromJson(j as Json),
  ];

  @override
  Future<TrialLesson> lesson(int id) async => (await lessons()).firstWhere(
    (l) => l.id == id,
    orElse: () =>
        throw const ApiException('Kelas tidak ditemukan', status: 404),
  );

  @override
  Future<void> saveAttempt(TrialAttempt attempt) async {
    final others = (await attempts()).where(
      (a) => a.lessonId != attempt.lessonId,
    );
    await _store.writeJson(_key, [
      for (final a in [...others, attempt]) a.toJson(),
    ]);
  }

  @override
  Future<List<TrialAttempt>> attempts() async {
    final raw = await _store.readJson(_key);
    if (raw is! List) return [];
    return [for (final a in raw) TrialAttempt.fromJson(a as Json)];
  }
}
