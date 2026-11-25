import 'package:flutter/foundation.dart';

class AppConfig {
  const AppConfig({required this.useMock, required this.apiBaseUrl});

  final bool useMock;
  final Uri apiBaseUrl;

  static AppConfig fromEnvironment() => AppConfig(
    useMock: const bool.fromEnvironment(
      'USE_MOCK',
      defaultValue: !kReleaseMode,
    ),
    apiBaseUrl: Uri.parse(
      const String.fromEnvironment(
        'API_BASE_URL',
        defaultValue: 'http://10.0.2.2:8000',
      ),
    ),
  );
}
