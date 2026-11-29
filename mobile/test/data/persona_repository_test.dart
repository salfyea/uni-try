import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:unitry/core/api/api_client.dart';
import 'package:unitry/data/persona_repository.dart';
import 'package:unitry/models/persona.dart';

import '../support/test_store.dart';

void main() {
  group('http', () {
    late http.Request sent;
    HttpPersonaRepository repo(Object? body, [int status = 200]) =>
        HttpPersonaRepository(
          ApiClient(
            baseUrl: Uri.parse('https://api.test'),
            client: MockClient((req) async {
              sent = req;
              return http.Response(
                body == null ? '' : jsonEncode(body),
                status,
              );
            }),
            readToken: () async => 't',
          ),
        );

    test('create posts the contract body and parses the persona', () async {
      final persona = jsonDecode(
        await DiskBundle().loadString('assets/mock/persona.json'),
      );
      final p = await repo(persona, 201).create(
        version: 'v1',
        depth: PersonaDepth.quick,
        signals: {'terstruktur': 2},
        open: const {},
        useAi: false,
      );
      expect(sent.url.path, '/api/me/persona');
      expect(jsonDecode(sent.body), {
        'version': 'v1',
        'depth': 'quick',
        'signals': {'terstruktur': 2},
        'open': {},
        'use_ai': false,
      });
      expect(
        (p.name, p.isFallback, p.matches.single.ref),
        ('Penjaga Ritme', true, '2'),
      );
    });

    test('consent uses PUT and DELETE', () async {
      await repo(null, 204).setConsent(true);
      expect((sent.method, sent.url.path), ('PUT', '/api/me/ai-consent'));
      await repo(null, 204).setConsent(false);
      expect(sent.method, 'DELETE');
    });

    test('current is null when nothing is stored', () async {
      expect(await repo(null).current(), isNull);
    });
  });

  test('questions parse with six quick scenarios', () async {
    final q = await FakePersonaRepository(DiskBundle()).questions();
    expect(q.version, 'v1');
    expect(
      q.scenarios.where((s) => s.depth == PersonaDepth.quick),
      hasLength(6),
    );
    expect(q.scenarios.first.options.first.signal, isNotNull);
    expect(q.open, isNotEmpty);
  });

  test(
    'fake marks results ai only after consent, and delete clears them',
    () async {
      final fake = FakePersonaRepository(DiskBundle());
      Future<Persona> make({bool useAi = true}) => fake.create(
        version: 'v1',
        depth: PersonaDepth.quick,
        signals: const {},
        open: const {},
        useAi: useAi,
      );
      expect((await make()).isFallback, isTrue);
      await fake.setConsent(true);
      expect((await make(useAi: false)).isFallback, isTrue);
      expect((await make()).isFallback, isFalse);
      expect(await fake.current(), isNotNull);
      await fake.delete();
      expect(await fake.current(), isNull);
    },
  );
}
