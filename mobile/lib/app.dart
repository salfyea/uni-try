import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'core/api/api_client.dart';
import 'core/clock.dart';
import 'core/scanner.dart';
import 'core/router/app_router.dart';
import 'data/booking_repository.dart';
import 'data/catalog_repository.dart';
import 'data/mock/mock_store.dart';
import 'data/passport_repository.dart';
import 'data/profile_repository.dart';
import 'data/recommendation_repository.dart';
import 'features/auth/auth_controller.dart';
import 'features/matchmaker/profile_controller.dart';

export 'core/clock.dart';
export 'core/scanner.dart';

/// Membuka tautan di luar aplikasi (formulir oprec, dsb.).
typedef OpenLink = Future<bool> Function(Uri uri);

/// Semua sumber data aplikasi; versi mock dan http punya bentuk yang sama.
class Repositories {
  const Repositories({
    required this.profile,
    required this.recommendations,
    required this.catalog,
    required this.bookings,
    required this.passport,
  });

  final ProfileRepository profile;
  final RecommendationRepository recommendations;
  final CatalogRepository catalog;
  final BookingRepository bookings;
  final PassportRepository passport;

  Repositories copyWith({
    ProfileRepository? profile,
    RecommendationRepository? recommendations,
    CatalogRepository? catalog,
    BookingRepository? bookings,
    PassportRepository? passport,
  }) => Repositories(
    profile: profile ?? this.profile,
    recommendations: recommendations ?? this.recommendations,
    catalog: catalog ?? this.catalog,
    bookings: bookings ?? this.bookings,
    passport: passport ?? this.passport,
  );
}

Repositories mockRepositories(MockStore store, {Clock clock = DateTime.now}) =>
    Repositories(
      profile: FakeProfileRepository(store),
      recommendations: FakeRecommendationRepository(store),
      catalog: FakeCatalogRepository(store),
      bookings: FakeBookingRepository(store, clock: clock),
      passport: FakePassportRepository(store),
    );

Repositories httpRepositories(ApiClient api) => Repositories(
  profile: HttpProfileRepository(api),
  recommendations: HttpRecommendationRepository(api),
  catalog: HttpCatalogRepository(api),
  bookings: HttpBookingRepository(api),
  passport: HttpPassportRepository(api),
);

class UniTryApp extends StatefulWidget {
  const UniTryApp({
    super.key,
    required this.repos,
    required this.auth,
    required this.profile,
    required this.clock,
    required this.openLink,
    required this.scanner,
    this.initialLocation = '/home',
  });

  final Repositories repos;
  final AuthController auth;
  final ProfileController profile;
  final Clock clock;
  final OpenLink openLink;
  final CodeScanner scanner;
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
      Provider<Clock>.value(value: widget.clock),
      Provider<OpenLink>.value(value: widget.openLink),
      Provider<CodeScanner>.value(value: widget.scanner),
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
