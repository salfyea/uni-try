import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:unitry/core/api/api_client.dart';
import 'package:unitry/core/api/api_exception.dart';
import 'package:unitry/data/catalog_repository.dart';
import 'package:unitry/models/enums.dart';

import '../support/fixtures.dart';
import '../support/test_store.dart';

void main() {
  group('http', () {
    late http.Request sent;
    HttpCatalogRepository repo(Object? body, [int status = 200]) =>
        HttpCatalogRepository(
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

    test('activities sends only the filters that are set', () async {
      await repo(fixture('activities')).activities(
        kind: ActivityKind.meetup,
        q: 'lari',
        campus: Campus.ganesha,
      );
      expect(sent.url.path, '/api/activities');
      expect(sent.url.queryParameters, {
        'kind': 'meetup',
        'q': 'lari',
        'campus': 'ganesha',
      });
    });

    test('blank search text is not sent', () async {
      await repo(fixture('activities')).activities(q: '  ');
      expect(sent.url.queryParameters, isEmpty);
    });

    test('activity and organizer use the contract paths', () async {
      await repo((fixture('activities') as List).first).activity(1);
      expect(sent.url.path, '/api/activities/1');
      await repo({...(fixture('providers') as List).first, 'activities': []})
          .organizer(1);
      expect(sent.url.path, '/api/providers/1');
    });

    test('logView and report post the contract bodies', () async {
      await repo(null, 204).logView(3);
      expect(sent.url.path, '/api/events');
      expect(jsonDecode(sent.body), {
        'type': 'view_activity',
        'activity_id': 3,
      });
      await repo(null, 201).report(3, 'Lokasi palsu');
      expect(sent.url.path, '/api/reports');
      expect(jsonDecode(sent.body), {
        'activity_id': 3,
        'reason': 'Lokasi palsu',
      });
    });
  });

  group('fake', () {
    test('filters by kind, text, and campus', () async {
      final fake = FakeCatalogRepository(await testStore());
      expect(await fake.activities(), hasLength(3));
      expect((await fake.activities(kind: ActivityKind.meetup)).single.id, 3);
      expect((await fake.activities(q: 'ROBOT')).single.id, 1);
      expect(await fake.activities(campus: Campus.jatinangor), isEmpty);
    });

    test('organizer includes its activities and unknown ids are 404', () async {
      final fake = FakeCatalogRepository(await testStore());
      expect(
        (await fake.organizer(3)).activities.single.title,
        'Lari Sore Saraga',
      );
      expect(
        fake.activity(99),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 404)),
      );
    });
  });
}
