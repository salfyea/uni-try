import 'dart:convert';

import 'package:flutter/services.dart';

import '../core/api/api_client.dart';
import '../core/api/api_exception.dart';
import '../core/storage/local_store.dart';
import '../models/json.dart';
import '../models/path_plan.dart';

abstract class PathRepository {
  Future<PathPlan?> current();
  Future<PathPlan> refresh(List<TrialSummary> trials);
  Future<void> setState(String key, PathStepState state);
  Future<void> delete();
}

class HttpPathRepository implements PathRepository {
  HttpPathRepository(this._api, this._local);
  final ApiClient _api;
  final LocalStore _local;
  static const _cache = 'path_cache';

  Future<PathPlan?> _keep(Object? json) async {
    await _local.writeJson(_cache, json);
    return json == null ? null : PathPlan.fromJson(json as Json);
  }

  /// Tanpa jaringan (ApiException tanpa status), jalur terakhir dari perangkat dipakai.
  Future<PathPlan?> _orCache(Future<Object?> Function() call) async {
    try {
      return await _keep(await call());
    } on ApiException catch (e) {
      final cached = await _local.readJson(_cache);
      if (e.status != null || cached is! Json) rethrow;
      return PathPlan.fromJson(cached, fromCache: true);
    }
  }

  @override
  Future<PathPlan?> current() => _orCache(() => _api.get('/api/me/path'));

  @override
  Future<PathPlan> refresh(List<TrialSummary> trials) async => (await _orCache(
    () => _api.post(
      '/api/me/path/refresh',
      body: {
        'trials': [for (final t in trials) t.toJson()],
      },
    ),
  ))!;

  @override
  Future<void> setState(String key, PathStepState state) =>
      _api.put('/api/me/path/steps/$key', body: {'state': state.name});

  @override
  Future<void> delete() async {
    await _api.delete('/api/me/path');
    await _local.remove(_cache);
  }
}

/// Mode mock: tanpa riwayat memberi "Mulai dari sini", dengan riwayat memberi contoh jalur lengkap.
class FakePathRepository implements PathRepository {
  FakePathRepository(this._bundle);
  final AssetBundle _bundle;
  Json? _plan;
  final _states = <String, String>{};

  PathPlan? _withStates() {
    final plan = _plan;
    if (plan == null) return null;
    final copy = jsonDecode(jsonEncode(plan)) as Json;
    for (final stage in copy['stages'] as List) {
      for (final s in (stage as Json)['steps'] as List) {
        (s as Json)['state'] = _states[s['key']] ?? 'open';
      }
    }
    return PathPlan.fromJson(copy);
  }

  @override
  Future<PathPlan?> current() async => _withStates();

  @override
  Future<PathPlan> refresh(List<TrialSummary> trials) async {
    _plan = trials.isEmpty
        ? {
            'source': 'fallback',
            'focus': null,
            'basis': {
              'stamps': 0,
              'reflections': 0,
              'persona': false,
              'trials': 0,
            },
            'stages': [
              {
                'stage': 'now',
                'title': 'Mulai dari sini',
                'steps': [
                  {
                    'key': 't-umum',
                    'kind': 'trial',
                    'ref': 'umum',
                    'title': 'Coba satu kelas singkat dulu',
                    'why': ['Belum ada riwayat, jadi mulai dari mencoba'],
                    'when': null,
                    'reliability': 'terverifikasi',
                    'guide_id': null,
                    'sources': [],
                    'state': 'open',
                  },
                ],
              },
            ],
          }
        : jsonDecode(await _bundle.loadString('assets/mock/path.json')) as Json;
    return _withStates()!;
  }

  @override
  Future<void> setState(String key, PathStepState state) async =>
      _states[key] = state.name;

  @override
  Future<void> delete() async {
    _plan = null;
    _states.clear();
  }
}
