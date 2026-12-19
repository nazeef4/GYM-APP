import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthState, GoTrueClient, OtpType, OAuthProvider as SupabaseOAuthProvider,
         FunctionsException, SignOutScope, SupabaseClient, User, UserAttributes;

import '../../core/errors.dart';
import '../supabase/supabase_service.dart';

/// Narrow auth interface consumed by the UI layer — keeps screens testable
/// with in-memory fakes (no Supabase runtime required in widget tests).
abstract class AuthGateway {
  User? get currentUser;
  bool get hasSession;
  Stream<AuthState> get onAuthStateChange;

  // UI never consumes the User directly; concrete impl returns Future<User>
  // which is a valid covariant override of Future<void>.
  Future<void> login({required String email, required String password});
  Future<void> register({
    required String email,
    required String password,
    required String displayName,
  });
  Future<void> signInWithGoogle();
  Future<void> signInWithApple();
  void continueAsGuest();
  Future<void> sendPasswordReset(String email);
  Future<void> updatePassword(String newPassword);
  Future<void> resendConfirmation(String email);
  Future<void> signOut();
  Future<void> deleteAccount();
}

/// Authentication repository — email/password, OAuth (Google, Apple), guest
/// mode, password reset, session handling and account deletion.
///
/// All session persistence is handled by supabase_flutter (Keychain /
/// Keystore via flutter_secure_storage under the hood). Passwords are NEVER
/// stored or logged by this app.
class AuthRepository implements AuthGateway {
  AuthRepository({SupabaseClient? client}) : _client = client ?? SupabaseService.client;

  final SupabaseClient _client;
  GoTrueClient get _auth => _client.auth;

  User? get currentUser => _auth.currentUser;
  Stream<AuthState> get onAuthStateChange => _auth.onAuthStateChange;

  bool get hasSession => _auth.currentSession != null;

  /// Returns the user on success; throws [AuthException] otherwise.
  Future<User> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    _validateEmail(email);
    _validatePassword(password);
    if (displayName.trim().isEmpty) {
      throw const ValidationException('Please enter your name.');
    }
    try {
      final res = await _auth.signUp(
        email: email.trim(),
        password: password,
        data: {'display_name': displayName.trim()},
      );
      final user = res.user;
      if (user == null) {
        throw const AuthException('Registration failed. Please try again.');
      }
      if (res.session == null) {
        // email confirmation required — surfaced as unconfirmed sign-in
        throw AuthException(
          'confirmation_required',
          code: 'email_confirm_sent',
          cause: user,
        );
      }
      return user;
    } on AuthException {
      rethrow;
    } catch (e) {
      throw _mapAuthError(e);
    }
  }

  Future<User> login({required String email, required String password}) async {
    _validateEmail(email);
    if (password.isEmpty) throw const ValidationException('Password is required.');
    try {
      final res = await _auth.signInWithPassword(email: email.trim(), password: password);
      final user = res.user;
      if (user == null) throw const AuthException('Sign in failed.');
      return user;
    } catch (e) {
      throw _mapAuthError(e);
    }
  }

  /// Google Sign-In via Supabase OAuth (PKCE flow on mobile).
  Future<void> signInWithGoogle() async {
    try {
      await _auth.signInWithOAuth(
        Provider.google,
        redirectTo: 'io.flexanatomy://login-callback',
      );
    } catch (e) {
      throw _mapAuthError(e);
    }
  }

  /// Sign in with Apple via Supabase OAuth.
  Future<void> signInWithApple() async {
    try {
      await _auth.signInWithOAuth(
        SupabaseOAuthProvider.apple,
        redirectTo: 'io.flexanatomy://login-callback',
      );
    } catch (e) {
      throw _mapAuthError(e);
    }
  }

  /// Guest browsing: no account; public content remains readable via RLS
  /// anonymous policies. Guest users are prompted to create an account for
  /// tracking features.
  void continueAsGuest() {
    // Intentionally creates no session — local-only browsing state is held
    // by the UI layer (GuestModeNotifier).
  }

  Future<void> sendPasswordReset(String email) async {
    _validateEmail(email);
    try {
      await _auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: 'io.flexanatomy://reset-password',
      );
    } catch (e) {
      throw _mapAuthError(e);
    }
  }

  /// Completes a password recovery session (deep link → updatePassword).
  Future<void> updatePassword(String newPassword) async {
    _validatePassword(newPassword);
    try {
      await _auth.updateUser(UserAttributes(password: newPassword));
    } catch (e) {
      throw _mapAuthError(e);
    }
  }

  Future<void> resendConfirmation(String email) async {
    _validateEmail(email);
    try {
      await _auth.resend(email: email.trim(), type: OtpType.signup);
    } catch (e) {
      throw _mapAuthError(e);
    }
  }

  Future<void> signOut() async {
    try {
      await _auth.signOut(scope: SignOutScope.local);
    } catch (_) {
      // sign-out is best-effort; local session cleared regardless
    }
  }

  /// Account deletion: requests server-side cascade via edge function
  /// (POST /v1/users/me/delete) then clears the local session.
  Future<void> deleteAccount() async {
    try {
      if (_auth.currentSession == null) throw const AuthException('No active session.');
      // Server-side cascade (GDPR/store account-deletion requirement)
      await _client.functions.invoke('users-delete');
      await signOut();
    } on FunctionsException catch (e) {
      throw UnexpectedException(
        'Account deletion failed (${e.details ?? e.message}). Please contact support.',
      );
    } catch (e) {
      if (e is AppException) rethrow;
      throw _mapAuthError(e);
    }
  }

  // ------------------------------------------------------------- helpers ---
  static void _validateEmail(String email) {
    final trimmed = email.trim();
    final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(trimmed);
    if (!ok) throw const ValidationException('Enter a valid email address.');
    if (trimmed.length > 254) throw const ValidationException('Email is too long.');
  }

  static void _validatePassword(String password) {
    if (password.length < 8) {
      throw const ValidationException('Password must be at least 8 characters.');
    }
    if (password.length > 128) {
      throw const ValidationException('Password is too long.');
    }
  }

  static AppException _mapAuthError(Object e) {
    if (e is AppException) return e;
    final msg = e.toString();
    if (msg.contains('Invalid login credentials')) {
      return const AuthException('Incorrect email or password.', code: 'invalid_credentials');
    }
    if (msg.contains('Email not confirmed')) {
      return const AuthException(
        'Please confirm your email first.',
        code: 'email_unconfirmed',
      );
    }
    if (msg.contains('already registered') || msg.contains('already been registered')) {
      return const AuthException('An account with this email already exists.', code: 'exists');
    }
    if (msg.contains('rate limit') || msg.contains('For security purposes')) {
      return const AuthException(
        'Too many attempts. Please wait a moment and retry.',
        code: 'rate_limited',
      );
    }
    if (msg.contains('weak') || msg.contains('password should')) {
      return const AuthException(
        'Password is too weak. Use at least 8 characters.',
        code: 'weak_password',
      );
    }
    return const UnexpectedException('Authentication failed. Please try again.');
  }
}

final authRepositoryProvider = Provider<AuthGateway>((ref) => AuthRepository());

/// Resolves once the initial session is restored (splash gate).
final authReadyProvider = FutureProvider<bool>((ref) async {
  // supabase_flutter restores the session during initialize(); this provider
  // simply observes the first emitted auth state.
  await SupabaseService.auth.currentSession;
  return true;
});

/// True while the user browses without an account.
final guestModeProvider = NotifierProvider<GuestModeNotifier, bool>(GuestModeNotifier.new);

class GuestModeNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void enable() => state = true;
  void disable() => state = false;
}
