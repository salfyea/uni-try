import 'features/onboarding/app_tour.dart';
import 'features/onboarding/welcome_gate.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'app.dart';
import 'core/api/api_client.dart';
import 'core/auth/token_store.dart';
import 'core/config.dart';
import 'core/storage/local_store.dart';
import 'data/auth_repository.dart';
import 'data/mock/mock_store.dart';
import 'features/auth/auth_controller.dart';
import 'features/avatar/avatar_controller.dart';
import 'features/settings/theme_controller.dart';
import 'features/matchmaker/profile_controller.dart';

/// Merakit aplikasi dari konfigurasi: data mock atau API asli.
Future<Widget> bootstrap(AppConfig config, {TokenStore? tokens}) async {
  final store = tokens ?? SecureTokenStore();

  if (kIsWeb) {
    final callback = Uri.tryParse(Uri.base.fragment);
    final tokenFromUrl = callback?.path == '/home'
        ? callback?.queryParameters['token']
        : null;
    if (tokenFromUrl != null && tokenFromUrl.isNotEmpty) {
      await store.write(tokenFromUrl);
    }
  }

  late final AuthController auth;
  final api = ApiClient(
    baseUrl: config.apiBaseUrl,
    client: http.Client(),
    readToken: store.read,
    onUnauthorized: () => auth.handleUnauthorized(),
  );
  final local = SecureLocalStore();
  final repos = config.useMock
      ? mockRepositories(await MockStore.load(rootBundle), local: local)
      : httpRepositories(api, local: local);
  auth = AuthController(
    config.useMock ? FakeAuthRepository() : HttpAuthRepository(api),
    store,
    demo: config.demo,
    local: local,
  );
  final profile = ProfileController(repos.profile)..follow(auth);
  await auth.restore();

  return UniTryApp(
    repos: repos,
    auth: auth,
    profile: profile,
    clock: DateTime.now,
    openLink: (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
    scanner: cameraScanner,
    avatarStore: SecureAvatarStore(),
    themeStore: SecureThemeStore(),
    localStore: local,
    welcome: await WelcomeGate.load(local),
    tour: await AppTourGate.load(local),
  );
}
