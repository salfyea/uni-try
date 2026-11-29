// Tes temuan review Gelombang 1 di sisi mobile (C2, I1, I6 sampai I9).
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:unitry/core/api/api_client.dart';
import 'package:unitry/core/api/api_exception.dart';
import 'package:unitry/core/auth/token_store.dart';
import 'package:unitry/core/storage/local_store.dart';
import 'package:unitry/data/auth_repository.dart';
import 'package:unitry/data/persona_repository.dart';
import 'package:unitry/features/auth/auth_controller.dart';
import 'package:unitry/models/persona.dart';

import '../../support/app_harness.dart';
import '../../support/test_store.dart';
import 'quest_test.dart' show toConsent, tapText;

class _Recording extends FakePersonaRepository {
  _Recording() : super(DiskBundle());
  final consents = <bool>[];
  final useAi = <bool>[];
  @override
  Future<void> setConsent(bool given) async {
    consents.add(given);
    await super.setConsent(given);
  }

  @override
  Future<Persona> create({
    required String version,
    required PersonaDepth depth,
    required Map<String, int> signals,
    required Map<String, String> open,
    required bool useAi,
  }) {
    this.useAi.add(useAi);
    return super.create(
      version: version,
      depth: depth,
      signals: signals,
      open: open,
      useAi: useAi,
    );
  }
}

class _QuestionsDownOnce extends FakePersonaRepository {
  _QuestionsDownOnce() : super(DiskBundle());
  var failed = false;
  @override
  Future<PersonaQuestions> questions() {
    if (!failed) {
      failed = true;
      throw const ApiException('Server sedang bangun, coba lagi.');
    }
    return super.questions();
  }
}

void main() {
  test('C2: signing out clears this account data from the device', () async {
    final local = MemoryLocalStore({
      'trial_attempts': '[]',
      'path_cache': '{}',
      'quest_progress': '{}',
      'lain': 'x',
    });
    final auth = AuthController(
      FakeAuthRepository(),
      MemoryTokenStore(),
      local: local,
    );
    await auth.login('a@mahasiswa.itb.ac.id', 'rahasia123');
    await auth.logout();
    for (final key in userDataKeys) {
      expect(await local.read(key), isNull, reason: key);
    }
    expect(await local.read('lain'), 'x');
  });

  test('I1: the persona request says whether AI may be used', () async {
    late http.Request sent;
    final repo = HttpPersonaRepository(
      ApiClient(
        baseUrl: Uri.parse('https://api.test'),
        client: MockClient((req) async {
          sent = req;
          return http.Response(
            await DiskBundle().loadString('assets/mock/persona.json'),
            201,
          );
        }),
        readToken: () async => 't',
      ),
    );
    await repo.create(
      version: 'v1',
      depth: PersonaDepth.quick,
      signals: const {},
      open: const {},
      useAi: false,
    );
    expect(jsonDecode(sent.body)['use_ai'], false);
  });

  testWidgets('I1: "Nanti saja" never touches consent and asks for no AI', (
    tester,
  ) async {
    final repo = _Recording();
    await pumpApp(
      tester,
      auth: await signedIn(),
      profile: null,
      override: (r, _) => r.copyWith(persona: repo),
    );
    await toConsent(tester);
    await tapText(tester, 'Nanti saja');
    expect(repo.consents, isEmpty);
    expect(repo.useAi, [false]);
  });

  testWidgets('I1: "Setuju" stores consent and asks for AI', (tester) async {
    final repo = _Recording();
    await pumpApp(
      tester,
      auth: await signedIn(),
      profile: null,
      override: (r, _) => r.copyWith(persona: repo),
    );
    await toConsent(tester);
    await tapText(tester, 'Setuju');
    expect(repo.consents, [true]);
    expect(repo.useAi, [true]);
  });

  testWidgets(
    'I6: the path can be deleted and AI consent withdrawn from the profile',
    (tester) async {
      final persona = _Recording();
      final h = await pumpApp(
        tester,
        auth: await signedIn(),
        initial: '/profile',
        override: (r, _) => r.copyWith(persona: persona),
      );
      await h.repos.paths.refresh(const []);
      await tapText(tester, 'Hapus jalurku');
      await tapText(tester, 'Hapus');
      expect(await h.repos.paths.current(), isNull);
      await tapText(tester, 'Cabut izin AI');
      await tapText(tester, 'Cabut');
      expect(persona.consents, [false]);
    },
  );

  testWidgets('I7: a persona match shows what it is', (tester) async {
    final repo = FakePersonaRepository(DiskBundle());
    await repo.create(
      version: 'v1',
      depth: PersonaDepth.quick,
      signals: const {},
      open: const {},
      useAi: false,
    );
    await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/persona',
      override: (r, _) => r.copyWith(persona: repo),
    );
    expect(find.text('Redesain Satu Layar Aplikasi Kampus'), findsOneWidget);
  });

  testWidgets('I8: a class opened from Tri Quest only offers the way back', (
    tester,
  ) async {
    await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/trial/4?from=quest',
    );
    await tester.tap(find.byKey(const Key('trial-next')));
    await tester.pumpAndSettle();
    await tapText(tester, 'Lampu kos mati tepat saat pesan itu masuk.');
    await tester.tap(find.byKey(const Key('trial-next')));
    await tester.pumpAndSettle();
    await tapText(tester, 'Bikin jadwal harian');
    await tester.tap(find.byKey(const Key('trial-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('trial-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rating-4')));
    await tester.pumpAndSettle();
    expect(find.text('Kembali ke Tri Quest'), findsOneWidget);
    expect(find.text('Kenali persona kampusmu'), findsNothing);
    expect(find.text('Jelajah kegiatan'), findsNothing);
  });

  testWidgets('I9: deep quest offers a retry when questions fail to load', (
    tester,
  ) async {
    final repo = _QuestionsDownOnce();
    await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/quest/deep',
      override: (r, _) => r.copyWith(persona: repo),
    );
    expect(find.text('Server sedang bangun, coba lagi.'), findsOneWidget);
    await tapText(tester, 'Coba lagi');
    expect(find.text('Kartu 1 dari 6'), findsOneWidget);
  });
}
