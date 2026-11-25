import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/auth_controller.dart';
import '../../features/auth/login_page.dart';
import '../../features/auth/register_page.dart';
import '../../features/auth/verify_page.dart';
import '../../features/matchmaker/profile_controller.dart';
import '../../features/matchmaker/quiz_page.dart';
import '../../features/matchmaker/recommendations_page.dart';
import '../widgets/placeholder_page.dart';

const _authRoutes = {'/login', '/register', '/verify'};

GoRouter buildRouter(
  AuthController auth,
  ProfileController profile, {
  String initialLocation = '/home',
}) {
  GoRoute placeholder(String path, String title) =>
      GoRoute(path: path, builder: (_, _) => PlaceholderPage(title));

  return GoRouter(
    initialLocation: initialLocation,
    refreshListenable: Listenable.merge([auth, profile]),
    redirect: (_, state) {
      final onAuthPage = _authRoutes.contains(state.matchedLocation);
      if (!auth.isLoggedIn) return onAuthPage ? null : '/login';
      if (onAuthPage) return '/home';
      if (profile.needsQuiz && state.matchedLocation != '/quiz') return '/quiz';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterPage()),
      GoRoute(path: '/verify', builder: (_, _) => const VerifyPage()),
      GoRoute(path: '/quiz', builder: (_, _) => const QuizPage()),
      placeholder('/home', 'Beranda'),
      placeholder('/explore', 'Jelajah'),
      placeholder('/schedule', 'Jadwal saya'),
      placeholder('/passport', 'Passport'),
      placeholder('/profile', 'Profil'),
      GoRoute(
        path: '/recommendations',
        builder: (_, _) => const RecommendationsPage(),
      ),
      placeholder('/providers/:id', 'Penyelenggara'),
      placeholder('/activities/:id', 'Kegiatan'),
      placeholder('/tickets/:sessionId', 'Tiket'),
      placeholder('/scan', 'Scan check-in'),
      placeholder('/reflect/:sessionId', 'Refleksi'),
    ],
  );
}
