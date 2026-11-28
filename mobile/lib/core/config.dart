import 'package:flutter/foundation.dart';

import 'auth/demo_account.dart';

class AppConfig {
  const AppConfig({required this.useMock, required this.apiBaseUrl, this.demo});

  final bool useMock;
  final Uri apiBaseUrl;

  /// Diisi lewat `--dart-define=DEMO_EMAIL=... --dart-define=DEMO_PASSWORD=...`.
  /// Kredensialnya ikut terkirim ke semua pengguna, jadi hanya untuk akun demo.
  final DemoAccount? demo;

  static AppConfig fromEnvironment() {
    const configuredUrl = String.fromEnvironment('API_BASE_URL');
    const useMock = bool.fromEnvironment(
      'USE_MOCK',
      defaultValue: !kReleaseMode,
    );
    // A release build that talks to a real server must be told where it is. Falling back to the
    // emulator address would ship an app that sends logins over cleartext HTTP to nowhere.
    if (kReleaseMode && !kIsWeb && !useMock && configuredUrl.isEmpty) {
      throw StateError(
        'Set --dart-define=API_BASE_URL=https://... for release builds.',
      );
    }
    if (configuredUrl.isNotEmpty &&
        Uri.parse(configuredUrl).scheme != 'https' &&
        kReleaseMode) {
      throw StateError('API_BASE_URL must use https in release builds.');
    }
    const demoEmail = String.fromEnvironment('DEMO_EMAIL');
    const demoPassword = String.fromEnvironment('DEMO_PASSWORD');
    return AppConfig(
      demo: demoEmail.isNotEmpty && demoPassword.isNotEmpty
          ? const DemoAccount(demoEmail, demoPassword)
          : null,
      useMock: useMock,
      apiBaseUrl: Uri.parse(
        configuredUrl.isNotEmpty
            ? configuredUrl
            : (kIsWeb ? Uri.base.origin : 'http://10.0.2.2:8000'),
      ),
    );
  }
}
