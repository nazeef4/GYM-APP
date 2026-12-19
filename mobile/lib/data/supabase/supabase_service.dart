import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/env.dart';

/// Central Supabase bootstrap. The anon key is publishable by design — every
/// data access is constrained by PostgreSQL RLS (docs/SECURITY_POLICY.md).
class SupabaseService {
  SupabaseService._();

  static Future<void> initialize() async {
    await Supabase.initialize(
      url: Env.supabaseUrl,
      anonKey: Env.supabaseAnonKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
        autoRefreshToken: true,
      ),
      realtimeClientOptions: const RealtimeClientOptions(
        eventsPerSecond: 2, // rate-limit friendly
      ),
    );
  }

  static SupabaseClient get client => Supabase.instance.client;
  static GoTrueClient get auth => Supabase.instance.client.auth;
}

final supabaseClientProvider = Provider<SupabaseClient>((ref) => SupabaseService.client);

/// Current authenticated user (null for guests / signed-out).
final currentUserProvider = Provider<User?>((ref) {
  final sub = SupabaseService.auth.onAuthStateChange.listen((state) => ref.invalidateSelf());
  ref.onDispose(sub.cancel);
  return SupabaseService.auth.currentUser;
});

/// Emits the current session on every auth state change (login/logout/expire).
final authStateProvider = StreamProvider<AuthState>((ref) =>
    SupabaseService.auth.onAuthStateChange);
