import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:unitry/app.dart';
import 'package:unitry/core/auth/token_store.dart';
import 'package:unitry/data/auth_repository.dart';
import 'package:unitry/data/mock/mock_store.dart';
import 'package:unitry/features/auth/auth_controller.dart';
import 'package:unitry/features/matchmaker/profile_controller.dart';
import 'package:unitry/features/onboarding/app_tour.dart';
import 'package:unitry/features/onboarding/welcome_gate.dart';
import 'package:unitry/models/profile.dart';

import 'test_store.dart';

AuthController fakeAuth() =>
    AuthController(FakeAuthRepository(), MemoryTokenStore());

Future<AuthController> signedIn() async {
  final auth = fakeAuth();
  await auth.login('a@mahasiswa.itb.ac.id', 'rahasia123');
  return auth;
}

class Harness {
  Harness(this.router, this.store, this.repos);
  final GoRouter router;
  final MockStore store;
  final Repositories repos;

  /// Lokasi rute teratas, termasuk rute hasil push.
  String get location {
    final config = router.routerDelegate.currentConfiguration;
    final top = config.last;
    return top is ImperativeRouteMatch
        ? top.matches.uri.toString()
        : config.uri.toString();
  }
}

/// Menjalankan aplikasi penuh di atas data mock. Profil default terisi
/// supaya user yang login langsung ke Beranda; kirim `profile: null` untuk user baru.
Future<Harness> pumpApp(
  WidgetTester tester, {
  AuthController? auth,
  String initial = '/home',
  Profile? profile = sampleProfile,
  Repositories Function(Repositories repos, MockStore store)? override,
  void Function(MockStore)? seed,
  OpenLink? openLink,
  CodeScanner? scanner,
  WelcomeGate? welcome,
  AppTourGate? tour,
}) async {
  // Ukuran HP yang tinggi: layar kini lebih panjang, dan daftar malas hanya membangun yang terlihat.
  tester.view.physicalSize = const Size(400, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final store = await testStore();
  store.put('profile', profile?.toJson());
  seed?.call(store);
  final base = mockRepositories(
    store,
    clock: () => MockStore.anchor,
    bundle: DiskBundle(),
  );
  final repos = override?.call(base, store) ?? base;
  final a = auth ?? fakeAuth();
  final profileController = ProfileController(repos.profile)..follow(a);
  await tester.pumpWidget(
    UniTryApp(
      repos: repos,
      auth: a,
      profile: profileController,
      initialLocation: initial,
      clock: () => MockStore.anchor,
      openLink: openLink ?? (_) async => true,
      scanner: scanner ?? (_) => const SizedBox.shrink(),
      welcome: welcome,
      tour: tour,
    ),
  );
  await tester.pumpAndSettle();
  final router = GoRouter.of(tester.element(find.byType(Navigator).first));
  return Harness(router, store, repos);
}

String location(Harness h) => h.location;
