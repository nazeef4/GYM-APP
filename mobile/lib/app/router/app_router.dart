import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth_gate.dart';
import '../../features/anatomy/anatomy_screen.dart';
import '../../features/auth/forgot_password_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/register_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/exercises/exercise_detail_screen.dart';
import '../../features/exercises/exercise_library_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/subscriptions/paywall_screen.dart';
import '../../features/tutorials/tutorial_screen.dart';
import '../../features/workouts/plan_editor_screen.dart';
import '../../features/workouts/session_screen.dart';
import '../../features/workouts/workout_history_screen.dart';
import '../../features/workouts/workout_plans_screen.dart';
import '../splash_screen.dart';
import 'shell_scaffold.dart';

/// Routes that require an authenticated account (tracking is RLS-protected).
const _accountRoutes = ['workouts', 'session', 'history', 'profile', 'onboarding'];

bool _requiresAccount(String location) {
  final segment = location.split('/').where((s) => s.isNotEmpty).firstOrNull;
  return segment != null && _accountRoutes.contains(segment);
}

final rootNavigatorKey = GlobalKey<NavigatorState>();

final appRouterProvider = Provider<GoRouter>((ref) {
  // GoRouter re-runs redirects whenever this ValueNotifier ticks.
  final refresh = ValueNotifier<AuthGateState>(ref.read(authGateProvider));
  ref.listen<AuthGateState>(authGateProvider, (_, next) => refresh.value = next);
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: refresh,
    debugLogDiagnostics: false,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      final gate = refresh.value;
      final onAuthScreen = loc == '/login' || loc == '/register' || loc == '/forgot';

      if (loc == '/splash') {
        if (!gate.resolved) return null; // hold until the session is restored
        return gate.needsOnboarding ? '/onboarding' : '/home';
      }
      if (gate.resolved && onAuthScreen) {
        return gate.needsOnboarding ? '/onboarding' : '/home';
      }
      if (!gate.resolved && _requiresAccount(loc)) {
        return '/login?next=${Uri.encodeComponent(loc)}';
      }
      if (gate.resolved &&
          gate.needsOnboarding &&
          !onAuthScreen &&
          loc != '/onboarding' &&
          loc != '/paywall') {
        return '/onboarding';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
      GoRoute(
        path: '/login',
        builder: (_, s) => LoginScreen(next: s.uri.queryParameters['next']),
      ),
      GoRoute(path: '/register', builder: (_, __) => const RegisterScreen()),
      GoRoute(path: '/forgot', builder: (_, __) => const ForgotPasswordScreen()),
      GoRoute(path: '/onboarding', builder: (_, __) => const OnboardingScreen()),
      GoRoute(
        path: '/paywall',
        builder: (_, s) => PaywallScreen(reason: s.uri.queryParameters['reason']),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => ShellScaffold(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/home', builder: (_, __) => const DashboardScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/anatomy', builder: (_, __) => const AnatomyScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/workouts', builder: (_, __) => const WorkoutPlansScreen()),
            GoRoute(
              path: '/plan/:id',
              builder: (_, s) => PlanEditorScreen(planId: s.pathParameters['id']!),
            ),
            GoRoute(
              path: '/session/:id',
              builder: (_, s) => SessionScreen(sessionId: s.pathParameters['id']!),
            ),
            GoRoute(path: '/history', builder: (_, __) => const WorkoutHistoryScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/library', builder: (_, __) => const ExerciseLibraryScreen()),
            GoRoute(
              path: '/library/exercise/:slug',
              builder: (_, s) => ExerciseDetailScreen(slug: s.pathParameters['slug']!),
            ),
            GoRoute(
              path: '/tutorial/:slug',
              builder: (_, s) => TutorialScreen(exerciseSlug: s.pathParameters['slug']!),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen()),
          ]),
        ],
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Page not found'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => state.uri.path == '/home' ? null : context.go('/home'),
              child: const Text('Go home'),
            ),
          ],
        ),
      ),
    ),
  );
  ref.onDispose(router.dispose);
  return router;
});
