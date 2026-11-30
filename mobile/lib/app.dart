import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'core/api/api_client.dart';
import 'core/clock.dart';
import 'core/scanner.dart';
import 'core/router/app_router.dart';
import 'data/booking_repository.dart';
import 'data/buddy_repository.dart';
import 'data/catalog_repository.dart';
import 'data/directory_repository.dart';
import 'data/mock/mock_store.dart';
import 'data/open_house_repository.dart';
import 'data/passport_repository.dart';
import 'data/profile_repository.dart';
import 'data/trial_repository.dart';
import 'data/persona_repository.dart';
import 'data/path_repository.dart';
import 'core/storage/local_store.dart';
import 'data/recommendation_repository.dart';
import 'features/auth/auth_controller.dart';
import 'features/onboarding/app_tour.dart';
import 'features/onboarding/welcome_gate.dart';
import 'features/avatar/avatar_controller.dart';
import 'features/progress/progress_controller.dart';
import 'features/settings/theme_controller.dart';
import 'ui/phone_frame.dart';
import 'ui/theme.dart';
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
    required this.directory,
    required this.openHouses,
    required this.buddies,
    required this.trials,
    required this.persona,
    required this.paths,
  });

  final ProfileRepository profile;
  final RecommendationRepository recommendations;
  final CatalogRepository catalog;
  final BookingRepository bookings;
  final PassportRepository passport;
  final DirectoryRepository directory;
  final OpenHouseRepository openHouses;
  final BuddyRepository buddies;
  final TrialRepository trials;
  final PersonaRepository persona;
  final PathRepository paths;

  Repositories copyWith({
    ProfileRepository? profile,
    RecommendationRepository? recommendations,
    CatalogRepository? catalog,
    BookingRepository? bookings,
    PassportRepository? passport,
    DirectoryRepository? directory,
    OpenHouseRepository? openHouses,
    BuddyRepository? buddies,
    TrialRepository? trials,
    PersonaRepository? persona,
    PathRepository? paths,
  }) => Repositories(
    profile: profile ?? this.profile,
    recommendations: recommendations ?? this.recommendations,
    catalog: catalog ?? this.catalog,
    bookings: bookings ?? this.bookings,
    passport: passport ?? this.passport,
    directory: directory ?? this.directory,
    openHouses: openHouses ?? this.openHouses,
    buddies: buddies ?? this.buddies,
    trials: trials ?? this.trials,
    persona: persona ?? this.persona,
    paths: paths ?? this.paths,
  );
}

Repositories mockRepositories(
  MockStore store, {
  Clock clock = DateTime.now,
  LocalStore? local,
  AssetBundle? bundle,
}) => Repositories(
  profile: FakeProfileRepository(store),
  recommendations: FakeRecommendationRepository(store),
  catalog: FakeCatalogRepository(store, clock: clock),
  bookings: FakeBookingRepository(store, clock: clock),
  passport: FakePassportRepository(store),
  directory: FakeDirectoryRepository(store),
  openHouses: FakeOpenHouseRepository(clock: clock),
  buddies: FakeBuddyRepository(),
  trials: LocalTrialRepository(
    bundle ?? rootBundle,
    local ?? MemoryLocalStore(),
  ),
  persona: FakePersonaRepository(bundle ?? rootBundle),
  paths: FakePathRepository(bundle ?? rootBundle),
);

Repositories httpRepositories(ApiClient api, {LocalStore? local}) =>
    Repositories(
      profile: HttpProfileRepository(api),
      recommendations: HttpRecommendationRepository(api),
      catalog: HttpCatalogRepository(api),
      bookings: HttpBookingRepository(api),
      passport: HttpPassportRepository(api),
      directory: HttpDirectoryRepository(api),
      openHouses: HttpOpenHouseRepository(api),
      buddies: HttpBuddyRepository(api),
      trials: HttpTrialRepository(api),
      persona: HttpPersonaRepository(api),
      paths: HttpPathRepository(api, local ?? MemoryLocalStore()),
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
    this.avatarStore,
    this.themeStore,
    this.localStore,
    this.welcome,
    this.tour,
  });

  final Repositories repos;
  final AuthController auth;
  final ProfileController profile;
  final Clock clock;
  final OpenLink openLink;
  final CodeScanner scanner;
  final String initialLocation;

  /// Tempat menyimpan karakter pengguna; bawaannya hanya di memori.
  final AvatarStore? avatarStore;

  /// Tempat menyimpan pilihan tema; bawaannya hanya di memori.
  final ThemeStore? themeStore;

  /// Data pengguna di perangkat (Tri Quest, cache jalur); bawaannya hanya di memori.
  final LocalStore? localStore;

  /// Sambutan untuk perangkat baru; kosong berarti tidak ada sambutan (tes).
  final WelcomeGate? welcome;

  /// Tur singkat di Beranda; kosong berarti tidak ada tur (tes).
  final AppTourGate? tour;

  @override
  State<UniTryApp> createState() => _UniTryAppState();
}

class _UniTryAppState extends State<UniTryApp> {
  late final GoRouter _router = buildRouter(
    widget.auth,
    widget.profile,
    initialLocation: widget.initialLocation,
    welcome: _welcome,
  );
  late final AvatarController _avatar = AvatarController(
    widget.avatarStore ?? MemoryAvatarStore(),
  )..load();
  late final LocalStore _local = widget.localStore ?? MemoryLocalStore();
  late final AppTourGate _tour =
      widget.tour ?? AppTourGate(_local, pending: false);
  late final WelcomeGate _welcome =
      widget.welcome ?? WelcomeGate(_local, pending: false);
  late final ThemeController _theme = ThemeController(
    widget.themeStore ?? MemoryThemeStore(),
  )..load();
  late final ProgressController _progress = ProgressController(
    widget.repos,
    widget.clock,
    hasProfile: () => widget.profile.hasProfile,
  )..follow(widget.auth);

  @override
  void dispose() {
    _theme.dispose();
    if (widget.welcome == null) _welcome.dispose();
    if (widget.tour == null) _tour.dispose();
    _avatar.dispose();
    _progress.dispose();
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      Provider.value(value: widget.repos),
      Provider<LocalStore>.value(value: _local),
      Provider<Clock>.value(value: widget.clock),
      Provider<OpenLink>.value(value: widget.openLink),
      Provider<CodeScanner>.value(value: widget.scanner),
      ChangeNotifierProvider.value(value: widget.auth),
      ChangeNotifierProvider.value(value: widget.profile),
      ChangeNotifierProvider.value(value: _avatar),
      ChangeNotifierProvider.value(value: _progress),
      ChangeNotifierProvider.value(value: _theme),
      ChangeNotifierProvider.value(value: _welcome),
      ChangeNotifierProvider.value(value: _tour),
    ],
    child: Consumer<ThemeController>(
      builder: (_, theme, _) => MaterialApp.router(
        title: 'UniTRY',
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: theme.mode,
        routerConfig: _router,
        builder: (_, child) =>
            PhoneFrame(child: NightBackdrop(child: child ?? const SizedBox())),
      ),
    ),
  );
}
