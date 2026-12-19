import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/repositories/profile_repository.dart';
import '../data/supabase/supabase_service.dart';

/// Resolved auth state consumed by the router redirect.
class AuthGateState {
  const AuthGateState({required this.resolved, this.needsOnboarding = false});

  /// True once the initial session restore has completed.
  final bool resolved;

  /// Signed in but onboarding fields not yet saved (and not skipped).
  final bool needsOnboarding;

  static const unresolved = AuthGateState(resolved: false);
}

/// Set by the onboarding screen when the user explicitly skips — prevents the
/// router from trapping them in a redirect loop.
final onboardingSkippedProvider =
    NotifierProvider<OnboardingSkippedNotifier, bool>(OnboardingSkippedNotifier.new);

class OnboardingSkippedNotifier extends Notifier<bool> {
  @override
  bool build() => false;
  void skip() => state = true;
  void reset() => state = false;
}

/// Combines auth stream + profile completeness into one router gate.
final authGateProvider = Provider<AuthGateState>((ref) {
  final authAsync = ref.watch(authStateProvider);
  final user = SupabaseService.auth.currentUser;

  // Still restoring the session → unresolved
  if (authAsync.isLoading && user == null) return AuthGateState.unresolved;

  if (user == null) {
    return const AuthGateState(resolved: true);
  }

  final skipped = ref.watch(onboardingSkippedProvider);
  if (skipped) return const AuthGateState(resolved: true);

  final profileAsync = ref.watch(profileProvider);
  return profileAsync.when(
    loading: () => const AuthGateState(resolved: true), // don't block navigation while loading
    error: (_, __) => const AuthGateState(resolved: true), // offline → don't lock the user out
    data: (profile) => AuthGateState(
      resolved: true,
      needsOnboarding: !profile.onboardingComplete,
    ),
  );
});

/// True when the user is browsing with a live session.
final isAuthenticatedProvider = Provider<bool>(
  (ref) => SupabaseService.auth.currentSession != null,
);
