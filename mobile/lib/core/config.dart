import 'package:flutter/foundation.dart';

class AppConfig {
  const AppConfig({required this.useMock, required this.apiBaseUrl});

  final bool useMock;
  final Uri apiBaseUrl;

  static AppConfig fromEnvironment() {
    const configuredUrl = String.fromEnvironment('API_BASE_URL');
    return AppConfig(
      useMock: const bool.fromEnvironment(
        'USE_MOCK',
        defaultValue: !kReleaseMode,
      ),
      apiBaseUrl: Uri.parse(
        configuredUrl.isNotEmpty
            ? configuredUrl
            : (kIsWeb ? Uri.base.origin : 'http://10.0.2.2:8000'),
      ),
    );
  }
}
