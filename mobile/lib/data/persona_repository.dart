import 'dart:convert';

import 'package:flutter/services.dart';

import '../core/api/api_client.dart';
import '../models/json.dart';
import '../models/persona.dart';

abstract class PersonaRepository {
  Future<PersonaQuestions> questions();
  Future<void> setConsent(bool given);
  Future<Persona> create({
    required String version,
    required PersonaDepth depth,
    required Map<String, int> signals,
    required Map<String, String> open,
    required bool useAi,
  });
  Future<Persona?> current();
  Future<void> delete();
}

class HttpPersonaRepository implements PersonaRepository {
  HttpPersonaRepository(this._api);
  final ApiClient _api;

  @override
  Future<PersonaQuestions> questions() async => PersonaQuestions.fromJson(
    await _api.get('/api/persona/questions') as Json,
  );

  @override
  Future<void> setConsent(bool given) => given
      ? _api.put('/api/me/ai-consent')
      : _api.delete('/api/me/ai-consent');

  @override
  Future<Persona> create({
    required String version,
    required PersonaDepth depth,
    required Map<String, int> signals,
    required Map<String, String> open,
    required bool useAi,
  }) async => Persona.fromJson(
    await _api.post(
      '/api/me/persona',
      body: {
        'version': version,
        'depth': depth.name,
        'signals': signals,
        'open': open,
        'use_ai': useAi,
      },
    ) as Json,
  );

  @override
  Future<Persona?> current() async {
    final json = await _api.get('/api/me/persona');
    return json == null ? null : Persona.fromJson(json as Json);
  }

  @override
  Future<void> delete() => _api.delete('/api/me/persona');
}

/// Mode mock: pertanyaan dan contoh persona dari aset; hasil "AI" hanya setelah consent.
class FakePersonaRepository implements PersonaRepository {
  FakePersonaRepository(this._bundle);
  final AssetBundle _bundle;
  bool _consent = false;
  Persona? _current;

  Future<Json> _load(String name) async =>
      jsonDecode(await _bundle.loadString('assets/mock/$name.json')) as Json;

  @override
  Future<PersonaQuestions> questions() async =>
      PersonaQuestions.fromJson(await _load('persona_questions'));

  @override
  Future<void> setConsent(bool given) async {
    _consent = given;
    if (!given) _current = null;
  }

  @override
  Future<Persona> create({
    required String version,
    required PersonaDepth depth,
    required Map<String, int> signals,
    required Map<String, String> open,
    required bool useAi,
  }) async => _current = Persona.fromJson({
    ...await _load('persona'),
    'source': useAi && _consent ? 'ai' : 'fallback',
  });

  @override
  Future<Persona?> current() async => _current;

  @override
  Future<void> delete() async => _current = null;
}
