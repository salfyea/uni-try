import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'app.dart';
import 'core/api/api_client.dart';
import 'core/auth/token_store.dart';
import 'core/config.dart';
import 'data/auth_repository.dart';
import 'data/mock/mock_store.dart';
import 'features/auth/auth_controller.dart';
import 'features/matchmaker/profile_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = AppConfig.fromEnvironment();
  final tokens = SecureTokenStore();

  late final AuthController auth;
  final api = ApiClient(
    baseUrl: config.apiBaseUrl,
    client: http.Client(),
    readToken: tokens.read,
    onUnauthorized: () => auth.handleUnauthorized(),
  );
  final repos = config.useMock
      ? mockRepositories(await MockStore.load(rootBundle))
      : httpRepositories(api);
  auth = AuthController(
    config.useMock ? FakeAuthRepository() : HttpAuthRepository(api),
    tokens,
  );
  final profile = ProfileController(repos.profile)..follow(auth);
  await auth.restore();

  runApp(
    UniTryApp(
      repos: repos,
      auth: auth,
      profile: profile,
      clock: DateTime.now,
      openLink: (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
      scanner: cameraScanner,
    ),
  );
}
