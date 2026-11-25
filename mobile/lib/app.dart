import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'core/api/api_client.dart';
import 'core/router/app_router.dart';
import 'data/mock/mock_store.dart';
import 'data/profile_repository.dart';
import 'data/recommendation_repository.dart';
import 'features/auth/auth_controller.dart';
import 'features/matchmaker/profile_controller.dart';

/// Semua sumber data aplikasi; versi mock dan http punya bentuk yang sama.
class Repositories {
  const Repositories({required this.profile, required this.recommendations});

  final ProfileRepository profile;
  final RecommendationRepository recommendations;

  Repositories copyWith({
    ProfileRepository? profile,
    RecommendationRepository? recommendations,
  }) => Repositories(
    profile: profile ?? this.profile,
    recommendations: recommendations ?? this.recommendations,
  );
}

Repositories mockRepositories(MockStore store) => Repositories(
  profile: FakeProfileRepository(store),
  recommendations: FakeRecommendationRepository(store),
);

Repositories httpRepositories(ApiClient api) => Repositories(
  profile: HttpProfileRepository(api),
  recommendations: HttpRecommendationRepository(api),
);

class UniTryApp extends StatefulWidget {
  const UniTryApp({
    super.key,
    required this.repos,
    required this.auth,
    required this.profile,
    this.initialLocation = '/home',
  });

  final Repositories repos;
  final AuthController auth;
  final ProfileController profile;
  final String initialLocation;

  @override
  State<UniTryApp> createState() => _UniTryAppState();
}

class _UniTryAppState extends State<UniTryApp> {
  late final GoRouter _router = buildRouter(
    widget.auth,
    widget.profile,
    initialLocation: widget.initialLocation,
  );

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      Provider.value(value: widget.repos),
      ChangeNotifierProvider.value(value: widget.auth),
      ChangeNotifierProvider.value(value: widget.profile),
    ],
    child: MaterialApp.router(
      title: 'UniTRY',
      theme: ThemeData(colorSchemeSeed: const Color(0xFF1B4B9B)),
      routerConfig: _router,
    ),
  );
}
