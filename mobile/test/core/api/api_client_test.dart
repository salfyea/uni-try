import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:unitry/core/api/api_client.dart';
import 'package:unitry/core/api/api_exception.dart';

ApiClient clientWith(
  MockClientHandler handler, {
  String? token = 't1',
  void Function()? onUnauthorized,
  Duration timeout = const Duration(seconds: 5),
}) => ApiClient(
  baseUrl: Uri.parse('https://api.test'),
  client: MockClient(handler),
  readToken: () async => token,
  onUnauthorized: onUnauthorized,
  timeout: timeout,
);

void main() {
  test('sends bearer token and json headers', () async {
    late http.Request sent;
    final api = clientWith((req) async {
      sent = req;
      return http.Response('[]', 200);
    });

    await api.get('/api/tags');

    expect(sent.url.toString(), 'https://api.test/api/tags');
    expect(sent.headers['Authorization'], 'Bearer t1');
    expect(sent.headers['Content-Type'], startsWith('application/json'));
  });

  test('omits authorization header when there is no token', () async {
    late http.Request sent;
    final api = clientWith((req) async {
      sent = req;
      return http.Response('{}', 200);
    }, token: null);

    await api.post('/api/auth/login', body: {'email': 'a'});

    expect(sent.headers.containsKey('Authorization'), isFalse);
    expect(jsonDecode(sent.body), {'email': 'a'});
  });

  test('passes query parameters', () async {
    late http.Request sent;
    final api = clientWith((req) async {
      sent = req;
      return http.Response('[]', 200);
    });

    await api.get('/api/activities', query: {'q': 'lari', 'kind': 'meetup'});

    expect(sent.url.queryParameters, {'q': 'lari', 'kind': 'meetup'});
  });

  test('decodes json body on 200', () async {
    final api = clientWith((_) async => http.Response('{"id": 1}', 200));
    expect(await api.get('/x'), {'id': 1});
  });

  test('returns null on 204', () async {
    final api = clientWith((_) async => http.Response('', 204));
    expect(await api.put('/x'), isNull);
  });

  test('decodes non-ascii text as utf8', () async {
    final api = clientWith(
      (_) async => http.Response.bytes(
        utf8.encode('{"name": "Sénior"}'),
        200,
        headers: {'content-type': 'application/json'},
      ),
    );
    expect(await api.get('/x'), {'name': 'Sénior'});
  });

  test('maps {"error":"sesi penuh"} 409 to ApiException', () async {
    final api = clientWith(
      (_) async => http.Response('{"error": "sesi penuh"}', 409),
    );
    await expectLater(
      api.put('/api/sessions/1/booking'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.status, 'status', 409)
            .having((e) => e.message, 'message', 'sesi penuh'),
      ),
    );
  });

  test('non-json 502 body gives generic message', () async {
    final api = clientWith(
      (_) async => http.Response('<html>Bad Gateway</html>', 502),
    );
    await expectLater(
      api.get('/x'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.status, 'status', 502)
            .having(
              (e) => e.message,
              'message',
              'Server bermasalah, coba lagi sebentar.',
            ),
      ),
    );
  });

  test('timeout gives server waking message', () async {
    final api = clientWith(
      (_) => Completer<http.Response>().future,
      timeout: const Duration(milliseconds: 10),
    );
    await expectLater(
      api.get('/x'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          'Server sedang bangun, coba lagi.',
        ),
      ),
    );
  });

  test('connection failure gives offline message', () async {
    final api = clientWith((_) async => throw http.ClientException('no route'));
    await expectLater(
      api.get('/x'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          'Tidak ada koneksi internet.',
        ),
      ),
    );
  });

  test('401 calls onUnauthorized once and throws', () async {
    var calls = 0;
    final api = clientWith(
      (_) async => http.Response('{"error": "token tidak berlaku"}', 401),
      onUnauthorized: () => calls++,
    );
    await expectLater(api.get('/x'), throwsA(isA<ApiException>()));
    expect(calls, 1);
  });
}
