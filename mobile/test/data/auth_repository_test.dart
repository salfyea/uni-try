import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:unitry/core/api/api_client.dart';
import 'package:unitry/core/api/api_exception.dart';
import 'package:unitry/data/auth_repository.dart';

void main() {
  late http.Request sent;

  HttpAuthRepository repo(int status, String body) => HttpAuthRepository(
    ApiClient(
      baseUrl: Uri.parse('https://api.test'),
      client: MockClient((req) async {
        sent = req;
        return http.Response(body, status);
      }),
      readToken: () async => null,
    ),
  );

  test('login posts credentials and returns the token', () async {
    final token = await repo(
      200,
      '{"token": "tok", "user": {"id": 1, "email": "a"}}',
    ).login('a@mahasiswa.itb.ac.id', 'rahasia123');

    expect(sent.method, 'POST');
    expect(sent.url.path, '/api/auth/login');
    expect(jsonDecode(sent.body), {
      'email': 'a@mahasiswa.itb.ac.id',
      'password': 'rahasia123',
    });
    expect(token, 'tok');
  });

  test('register sends the consent version', () async {
    await repo(
      201,
      '{"id": 1, "email": "a"}',
    ).register('a@mahasiswa.itb.ac.id', 'rahasia123');
    expect(jsonDecode(sent.body)['consent_version'], consentVersion);
  });

  test('verify posts email and code and returns the token', () async {
    final token = await repo(
      200,
      '{"token": "tok2", "user": {"id": 1, "email": "a"}}',
    ).verify('a', '123456');
    expect(sent.url.path, '/api/auth/verify');
    expect(jsonDecode(sent.body), {'email': 'a', 'code': '123456'});
    expect(token, 'tok2');
  });

  test('account actions match the backend contract', () async {
    await repo(202, '').resendOtp('student@example.test');
    expect((sent.method, sent.url.path), ('POST', '/api/auth/resend-otp'));
    expect(jsonDecode(sent.body), {'email': 'student@example.test'});

    await repo(204, '').withdrawConsent();
    expect((sent.method, sent.url.path), ('DELETE', '/api/me/consent'));

    await repo(204, '').deleteAccount('test-password');
    expect((sent.method, sent.url.path), ('DELETE', '/api/me/account'));
    expect(jsonDecode(sent.body), {'password': 'test-password'});

    await repo(
      202,
      '',
    ).requestDeletionCode('student@example.test', 'test-password');
    expect(sent.url.path, '/api/auth/deletion-otp');

    await repo(
      204,
      '',
    ).confirmDeletion('student@example.test', 'test-password', '654321');
    expect(sent.url.path, '/api/auth/delete-account');
    expect(jsonDecode(sent.body), {
      'email': 'student@example.test',
      'password': 'test-password',
      'code': '654321',
    });
  });

  test('server error surfaces as ApiException', () async {
    expect(
      repo(400, '{"error": "email atau kata sandi salah"}').login('a', 'b'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          'email atau kata sandi salah',
        ),
      ),
    );
  });

  test('fake repo accepts the demo OTP and rejects others', () async {
    final fake = FakeAuthRepository();
    await fake.register('a@mahasiswa.itb.ac.id', 'rahasia123');
    expect(
      await fake.verify('a@mahasiswa.itb.ac.id', FakeAuthRepository.demoCode),
      isNotEmpty,
    );
    expect(
      fake.verify('a@mahasiswa.itb.ac.id', '000000'),
      throwsA(isA<ApiException>()),
    );
  });
}
