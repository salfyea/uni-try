import 'package:go_router/go_router.dart';

import '../../features/auth/auth_controller.dart';
import '../../features/auth/login_page.dart';
import '../../features/auth/register_page.dart';
import '../../features/auth/verify_page.dart';
import '../widgets/placeholder_page.dart';

const _authRoutes = {'/login', '/register', '/verify'};

GoRouter buildRouter(AuthController auth, {String initialLocation = '/home'}) {
  GoRoute placeholder(String path, String title) =>
      GoRoute(path: path, builder: (_, _) => PlaceholderPage(title));

  return GoRouter(
    initialLocation: initialLocation,
    refreshListenable: auth,
    redirect: (_, state) {
      final onAuthPage = _authRoutes.contains(state.matchedLocation);
      if (!auth.isLoggedIn) return onAuthPage ? null : '/login';
      if (onAuthPage) return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterPage()),
      GoRoute(path: '/verify', builder: (_, _) => const VerifyPage()),
      placeholder('/quiz', 'Kuis Matchmaker'),
      placeholder('/home', 'Beranda'),
      placeholder('/explore', 'Jelajah'),
      placeholder('/schedule', 'Jadwal saya'),
      placeholder('/passport', 'Passport'),
      placeholder('/profile', 'Profil'),
      placeholder('/recommendations', 'Rekomendasi'),
      placeholder('/providers/:id', 'Penyelenggara'),
      placeholder('/activities/:id', 'Kegiatan'),
      placeholder('/tickets/:sessionId', 'Tiket'),
      placeholder('/scan', 'Scan check-in'),
      placeholder('/reflect/:sessionId', 'Refleksi'),
    ],
  );
}
