import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../../features/onboarding/welcome_gate.dart';
import '../../features/onboarding/welcome_page.dart';
import '../../features/path/path_page.dart';
import '../../features/persona/persona_page.dart';
import '../../features/quest/quest_page.dart';
import '../../models/persona.dart';
import '../../features/trial/trial_page.dart';
import '../../features/auth/auth_controller.dart';
import '../../features/auth/login_page.dart';
import '../../features/auth/register_page.dart';
import '../../features/auth/verify_page.dart';
import '../../features/booking/schedule_page.dart';
import '../../features/booking/ticket_page.dart';
import '../../features/buddy/buddy_page.dart';
import '../../features/checkin/scan_page.dart';
import '../../features/directory/directory_page.dart';
import '../../features/interest_map/interest_map_page.dart';
import '../../features/open_house/open_house_page.dart';
import '../../features/oprec/oprec_page.dart';
import '../../features/recap/recap_page.dart';
import '../../features/story/story_page.dart';
import '../../features/passport/passport_page.dart';
import '../../features/profile/profile_page.dart';
import '../../features/reflection/reflection_page.dart';
import '../../features/explore/activity_page.dart';
import '../../features/explore/explore_page.dart';
import '../../features/explore/organizer_page.dart';
import '../../features/home/home_page.dart';
import '../../features/home/home_shell.dart';
import '../../features/matchmaker/profile_controller.dart';
import '../../features/matchmaker/quiz_page.dart';
import '../../features/matchmaker/recommendations_page.dart';

/// Id rute yang bukan angka diarahkan ke -1 agar layar menampilkan "tidak ditemukan".
int _id(GoRouterState s, [String name = 'id']) =>
    int.tryParse(s.pathParameters[name] ?? '') ?? -1;

const _authRoutes = {'/welcome', '/login', '/register', '/verify'};

GoRouter buildRouter(
  AuthController auth,
  ProfileController profile, {
  String initialLocation = '/home',
  WelcomeGate? welcome,
}) {
  return GoRouter(
    initialLocation: initialLocation,
    refreshListenable: Listenable.merge([auth, profile, ?welcome]),
    redirect: (_, state) {
      final loc = state.matchedLocation;
      if (loc == '/home' && state.uri.queryParameters.containsKey('token')) {
        return '/home';
      }
      final onAuthPage = _authRoutes.contains(loc);
      if (!auth.isLoggedIn) {
        // Perangkat yang belum melihat sambutan mendarat di sana, bukan langsung di layar masuk.
        if (loc == '/login' && (welcome?.pending ?? false)) return '/welcome';
        return onAuthPage ? null : '/login';
      }
      if (onAuthPage) return '/home';
      // Pengguna baru masuk lewat Tri Quest; kuis lama dan Trial Class tetap bisa dibuka dari sana.
      if (profile.needsQuiz &&
          !{'/quest', '/quiz'}.contains(loc) &&
          !loc.startsWith('/trial')) {
        return '/quest';
      }
      return null;
    },
    routes: [
      ShellRoute(
        builder: (_, state, child) =>
            HomeShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(path: '/home', builder: (_, _) => const HomePage()),
          GoRoute(path: '/explore', builder: (_, _) => const ExplorePage()),
          GoRoute(path: '/schedule', builder: (_, _) => const SchedulePage()),
          GoRoute(path: '/passport', builder: (_, _) => const PassportPage()),
          GoRoute(path: '/profile', builder: (_, _) => const ProfilePage()),
        ],
      ),
      GoRoute(path: '/welcome', builder: (_, _) => const WelcomePage()),
      GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterPage()),
      GoRoute(path: '/verify', builder: (_, _) => const VerifyPage()),
      GoRoute(path: '/quiz', builder: (_, _) => const QuizPage()),
      GoRoute(path: '/quest', builder: (_, _) => const QuestPage()),
      GoRoute(
        path: '/quest/deep',
        builder: (_, _) => const QuestPage(depth: PersonaDepth.deep),
      ),
      GoRoute(path: '/persona', builder: (_, _) => const PersonaPage()),
      GoRoute(path: '/path', builder: (_, _) => const PathPage()),
      GoRoute(
        path: '/recommendations',
        builder: (_, _) => const RecommendationsPage(),
      ),
      GoRoute(
        path: '/providers/:id',
        builder: (_, s) => OrganizerPage(id: _id(s)),
      ),
      GoRoute(
        path: '/activities/:id',
        builder: (_, s) => ActivityPage(id: _id(s)),
      ),
      GoRoute(
        path: '/tickets/:sessionId',
        builder: (_, s) => TicketPage(sessionId: _id(s, 'sessionId')),
      ),
      GoRoute(path: '/scan', builder: (_, _) => const ScanPage()),
      GoRoute(path: '/directory', builder: (_, _) => const DirectoryPage()),
      GoRoute(path: '/story', builder: (_, _) => const StoryPage()),
      GoRoute(path: '/oprec', builder: (_, _) => const OprecPage()),
      GoRoute(path: '/recap', builder: (_, _) => const RecapPage()),
      GoRoute(path: '/open-house', builder: (_, _) => const OpenHousePage()),
      GoRoute(path: '/map', builder: (_, _) => const InterestMapPage()),
      GoRoute(
        path: '/trial',
        builder: (_, s) => TrialListPage(tag: s.uri.queryParameters['tag']),
      ),
      GoRoute(
        path: '/trial/:id',
        builder: (_, s) => TrialPage(
          id: _id(s),
          fromQuest: s.uri.queryParameters['from'] == 'quest',
        ),
      ),
      GoRoute(
        path: '/buddy/:sessionId',
        builder: (_, s) => BuddyPage(sessionId: _id(s, 'sessionId')),
      ),
      GoRoute(
        path: '/reflect/:sessionId',
        builder: (_, s) => ReflectionPage(sessionId: _id(s, 'sessionId')),
      ),
    ],
  );
}
