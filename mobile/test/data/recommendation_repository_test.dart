import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:unitry/core/api/api_client.dart';
import 'package:unitry/data/recommendation_repository.dart';

import '../support/fixtures.dart';
import '../support/test_store.dart';

void main() {
  test('http repo reads recommendations from the contract path', () async {
    late http.Request sent;
    final repo = HttpRecommendationRepository(
      ApiClient(
        baseUrl: Uri.parse('https://api.test'),
        client: MockClient((req) async {
          sent = req;
          return http.Response(jsonEncode(fixture('recommendations')), 200);
        }),
        readToken: () async => 't',
      ),
    );

    final recs = await repo.fetch();
    expect(sent.url.path, '/api/me/recommendations');
    expect(recs.first.activity.title, 'Gerakkan Robot Pertamamu');
  });

  test('fake repo serves the mock store', () async {
    final recs = await FakeRecommendationRepository(await testStore()).fetch();
    expect(recs, hasLength(2));
  });
}
