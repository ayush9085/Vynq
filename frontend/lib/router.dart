import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'models/api_models.dart';
import 'motion.dart';
import 'screens/analytics/analytics_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/calculator/chemistry_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/chat/chat_list_screen.dart';
import 'screens/chat/chat_screen.dart';
import 'screens/home/home_screen.dart';
import 'screens/likes/likes_screen.dart';
import 'screens/matches/match_detail_screen.dart';
import 'screens/matches/matches_screen.dart';
import 'screens/navigation_shell.dart';
import 'screens/onboarding/analysis_screen.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'screens/profile/profile_screen.dart';
import 'screens/splash_screen.dart';
import 'services/api_service.dart';
import 'theme.dart';

CustomTransitionPage<void> _vynkPage({
  required GoRouterState state,
  required Widget child,
  Offset beginOffset = const Offset(0.05, 0),
}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: VynkMotion.medium,
    reverseTransitionDuration: VynkMotion.normal,
    transitionsBuilder: (context, animation, secondaryAnimation, page) {
      if (VynkMotion.reduceMotion(context)) return page;
      final curved = CurvedAnimation(
        parent: animation,
        curve: VynkMotion.easeOut,
        reverseCurve: VynkMotion.easeIn,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: beginOffset,
            end: Offset.zero,
          ).animate(curved),
          child: page,
        ),
      );
    },
  );
}

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

final router = GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: '/',
  redirect: (context, state) async {
    final location = state.matchedLocation;
    if (location == '/' || location.startsWith('/auth')) {
      return null;
    }
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('vynk_token');
    if (token == null || token.isEmpty) {
      return '/auth/login';
    }
    return null;
  },
  routes: [
    GoRoute(path: '/', builder: (context, state) => const SplashScreen()),
    GoRoute(
      path: '/auth/login',
      builder: (context, state) => const LoginScreen(),
    ),
    GoRoute(
      path: '/auth/register',
      builder: (context, state) => const RegisterScreen(),
    ),
    GoRoute(
      path: '/onboarding',
      builder: (context, state) => const OnboardingScreen(),
    ),
    GoRoute(
      path: '/analysis',
      pageBuilder: (context, state) {
        final result = state.extra is MbtiResult
            ? state.extra as MbtiResult
            : MbtiResult(
                mbti: 'ENFP',
                confidence: 0.85,
                message: 'Your personality profile is ready.',
              );
        return _vynkPage(
          state: state,
          child: AnalysisScreen(result: result),
          beginOffset: const Offset(0, 0.04),
        );
      },
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return NavigationShell(navigationShell: navigationShell);
      },
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/home',
              builder: (context, state) => const HomeScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/home/matches',
              builder: (context, state) => const MatchesScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/home/chat',
              builder: (context, state) => const ChatListScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/home/likes',
              builder: (context, state) => const LikesScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/home/profile',
              builder: (context, state) => const ProfileScreen(),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/home/match-detail',
      pageBuilder: (context, state) {
        final extra = state.extra;
        MatchItem? item;
        String? heroTag;
        if (extra is MatchItem) {
          item = extra;
        } else if (extra is Map) {
          final rawMatch = extra['match'];
          if (rawMatch is MatchItem) item = rawMatch;
          heroTag = extra['heroTag'] as String?;
        }
        if (item == null) {
          return _vynkPage(
            state: state,
            child: Scaffold(
              appBar: AppBar(title: const Text('Profile Unavailable')),
              body: Center(
                child: ElevatedButton(
                  onPressed: () => context.go('/home/matches'),
                  child: const Text('Back to Discover'),
                ),
              ),
            ),
          );
        }
        return _vynkPage(
          state: state,
          child: MatchDetailScreen(match: item, heroTag: heroTag),
          beginOffset: const Offset(0, 0.06),
        );
      },
    ),
    // Chat routes
    GoRoute(
      path: '/chat',
      pageBuilder: (context, state) => _vynkPage(
        state: state,
        child: const ChatListScreen(),
      ),
    ),
    GoRoute(
      path: '/chat/:userId',
      pageBuilder: (context, state) {
        final userId = state.pathParameters['userId']!;
        final rawExtra = state.extra;
        final extra = rawExtra is Map
            ? rawExtra.map((k, v) => MapEntry(k.toString(), v?.toString()))
            : const <String, String?>{};
        return _vynkPage(
          state: state,
          child: ChatScreen(
            otherUserId: userId,
            otherUserName: extra['name'] ?? 'User',
            otherUserMbti: extra['mbti'] ?? '',
            otherUserUsername: extra['username'],
            otherUserPhotoVersion: extra['photoVersion'],
          ),
        );
      },
    ),
    // Analytics
    GoRoute(
      path: '/analytics',
      pageBuilder: (context, state) => _vynkPage(
        state: state,
        child: const AnalyticsDashboardScreen(),
      ),
    ),
    // MBTI Chemistry Calculator
    GoRoute(
      path: '/calculator',
      pageBuilder: (context, state) => _vynkPage(
        state: state,
        child: const ChemistryScreen(),
      ),
    ),
    // Shared Profile Deep Link (/u/@username or /u/username)
    GoRoute(
      path: '/u/:username',
      pageBuilder: (context, state) {
        final raw = state.pathParameters['username'] ?? '';
        return _vynkPage(
          state: state,
          child: _SharedUsernameProfileScreen(username: raw),
        );
      },
    ),
  ],
);

class _SharedUsernameProfileScreen extends StatefulWidget {
  final String username;
  const _SharedUsernameProfileScreen({required this.username});

  @override
  State<_SharedUsernameProfileScreen> createState() =>
      _SharedUsernameProfileScreenState();
}

class _SharedUsernameProfileScreenState
    extends State<_SharedUsernameProfileScreen> {
  final _api = ApiService();
  late Future<MatchItem> _future;

  @override
  void initState() {
    super.initState();
    _future = _api.getUserByUsername(widget.username);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<MatchItem>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return Scaffold(
            backgroundColor: VynkColors.background,
            appBar: AppBar(title: Text('@${widget.username}')),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        if (snap.hasError || !snap.hasData) {
          return Scaffold(
            backgroundColor: VynkColors.background,
            appBar: AppBar(title: const Text('Profile Link')),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.person_search_rounded,
                      size: 52,
                      color: VynkColors.textMuted,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Could not find @${widget.username.replaceFirst(RegExp(r'^@+'), '')}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: VynkColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => context.go('/home'),
                      child: const Text('Go Home'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        return MatchDetailScreen(match: snap.data!);
      },
    );
  }
}
