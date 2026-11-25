import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import 'core/api/api_client.dart';
import 'core/auth/token_store.dart';
import 'core/config.dart';
import 'core/router/app_router.dart';
import 'data/auth_repository.dart';
import 'features/auth/auth_controller.dart';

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
  auth = AuthController(
    config.useMock ? FakeAuthRepository() : HttpAuthRepository(api),
    tokens,
  );
  await auth.restore();

  runApp(
    ChangeNotifierProvider.value(
      value: auth,
      child: MaterialApp.router(
        title: 'UniTRY',
        theme: ThemeData(
          colorSchemeSeed: const Color(0xFF1B4B9B),
          useMaterial3: true,
        ),
        routerConfig: buildRouter(auth),
      ),
    ),
  );
}
