import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:unitry/core/api/api_client.dart';
import 'package:unitry/data/profile_repository.dart';
import 'package:unitry/models/enums.dart';

import '../support/test_store.dart';

void main() {
  late http.Request sent;

  HttpProfileRepository repo(String body, [int status = 200]) =>
      HttpProfileRepository(
        ApiClient(
          baseUrl: Uri.parse('https://api.test'),
          client: MockClient((req) async {
            sent = req;
            return http.Response(body, status);
          }),
          readToken: () async => 't',
        ),
      );

  test('fetch returns null when the user has no profile yet', () async {
    expect(await repo('null').fetch(), isNull);
    expect(sent.url.path, '/api/me/profile');
  });

  test('save puts the profile json', () async {
    await repo('', 204).save(sampleProfile);
    expect(sent.method, 'PUT');
    expect(jsonDecode(sent.body), sampleProfile.toJson());
  });

  test('tags parse', () async {
    final tags = await repo('[{"slug":"ai","label":"AI","kind":"interest"}]')
        .tags();
    expect(sent.url.path, '/api/tags');
    expect(tags.single.kind, TagKind.interest);
  });

  test('fake repo stores the saved profile', () async {
    final store = await testStore();
    final fake = FakeProfileRepository(store);
    expect(await fake.fetch(), isNull);
    await fake.save(sampleProfile);
    expect((await fake.fetch())!.toJson(), sampleProfile.toJson());
    expect(await fake.tags(), hasLength(9));
  });
}
