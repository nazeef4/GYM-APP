import 'package:flexanatomy/core/errors.dart';
import 'package:flexanatomy/data/repositories/auth_repository.dart';
import 'package:flexanatomy/features/auth/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthState, User;

/// Fake auth gateway — validates client-side input handling and error
/// surfacing without a network (real GoTrue flows are covered by integration
/// tests against a local Supabase stack).
class FakeAuthRepository implements AuthGateway {
  FakeAuthRepository({this.loginError});

  final AppException? loginError;
  String? lastLoginEmail;
  int loginCalls = 0;

  @override
  Future<void> login({required String email, required String password}) async {
    loginCalls++;
    lastLoginEmail = email;
    if (loginError != null) throw loginError!;
  }

  @override
  Future<void> register({
    required String email,
    required String password,
    required String displayName,
  }) async {}

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<void> signInWithGoogle() async {}

  @override
  Future<void> signInWithApple() async {}

  @override
  Future<void> deleteAccount() async {}

  @override
  Future<void> updatePassword(String newPassword) async {}

  @override
  Future<void> resendConfirmation(String email) async {}

  @override
  Future<void> signOut() async {}

  @override
  void continueAsGuest() {}

  @override
  User? get currentUser => null;

  @override
  bool get hasSession => false;

  @override
  Stream<AuthState> get onAuthStateChange => const Stream.empty();
}

/// Phone-sized test viewport — the default 800x600 canvas clips the auth
/// form's lower buttons, which makes taps silently miss (warnIfMissed).
void _usePhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
}

Widget _appWith(Widget child, {required AuthGateway repo}) {
  final router = GoRouter(
    initialLocation: '/login',
    routes: [
      GoRoute(path: '/login', builder: (_, __) => child),
      GoRoute(path: '/home', builder: (_, __) => const Scaffold(body: Text('HOME'))),
      GoRoute(path: '/register', builder: (_, __) => const Scaffold(body: Text('REGISTER'))),
      GoRoute(path: '/forgot', builder: (_, __) => const Scaffold(body: Text('FORGOT'))),
    ],
  );
  return ProviderScope(
    overrides: [authRepositoryProvider.overrideWithValue(repo)],
    child: MaterialApp.router(routerConfig: router),
  );
}

void main() {
  group('LoginScreen', () {
    testWidgets('valid credentials navigate to /home', (tester) async {
      _usePhoneViewport(tester);
      final repo = FakeAuthRepository();
      await tester.pumpWidget(_appWith(const LoginScreen(), repo: repo));

      final emailField = find.byType(TextField).first;
      final passwordField = find.byType(TextField).at(1);
      await tester.ensureVisible(emailField);
      await tester.enterText(emailField, 'user@test.dev');
      await tester.ensureVisible(passwordField);
      await tester.enterText(passwordField, 'password123');
      final signIn = find.widgetWithText(FilledButton, 'Sign in');
      await tester.ensureVisible(signIn);
      await tester.tap(signIn);
      await tester.pumpAndSettle();

      expect(repo.loginCalls, 1);
      expect(repo.lastLoginEmail, 'user@test.dev');
      expect(find.text('HOME'), findsOneWidget);
    });

    testWidgets('invalid email is rejected client-side (no network call)',
        (tester) async {
      _usePhoneViewport(tester);
      final repo = FakeAuthRepository();
      await tester.pumpWidget(_appWith(const LoginScreen(), repo: repo));

      final emailField = find.byType(TextField).first;
      final passwordField = find.byType(TextField).at(1);
      await tester.ensureVisible(emailField);
      await tester.enterText(emailField, 'not-an-email');
      await tester.ensureVisible(passwordField);
      await tester.enterText(passwordField, 'password123');
      final signIn = find.widgetWithText(FilledButton, 'Sign in');
      await tester.ensureVisible(signIn);
      await tester.tap(signIn);
      await tester.pump();

      expect(repo.loginCalls, 0);
      expect(find.text('Enter a valid email address'), findsOneWidget);
    });

    testWidgets('server auth error is surfaced to the user', (tester) async {
      _usePhoneViewport(tester);
      final repo = FakeAuthRepository(
        loginError: const AuthException(
          'Incorrect email or password.',
          code: 'invalid_credentials',
        ),
      );
      await tester.pumpWidget(_appWith(const LoginScreen(), repo: repo));

      final emailField = find.byType(TextField).first;
      final passwordField = find.byType(TextField).at(1);
      await tester.ensureVisible(emailField);
      await tester.enterText(emailField, 'user@test.dev');
      await tester.ensureVisible(passwordField);
      await tester.enterText(passwordField, 'wrong-password');
      final signIn = find.widgetWithText(FilledButton, 'Sign in');
      await tester.ensureVisible(signIn);
      await tester.tap(signIn);
      await tester.pump();

      expect(find.text('Incorrect email or password.'), findsOneWidget);
      expect(find.text('HOME'), findsNothing);
    });

    testWidgets('guest mode navigates home without credentials', (tester) async {
      _usePhoneViewport(tester);
      final repo = FakeAuthRepository();
      await tester.pumpWidget(_appWith(const LoginScreen(), repo: repo));

      final guest = find.text('Browse as guest');
      await tester.ensureVisible(guest);
      await tester.tap(guest);
      await tester.pumpAndSettle();

      expect(repo.loginCalls, 0);
      expect(find.text('HOME'), findsOneWidget);
    });

    testWidgets('navigates to register and forgot screens', (tester) async {
      _usePhoneViewport(tester);
      final repo = FakeAuthRepository();
      await tester.pumpWidget(_appWith(const LoginScreen(), repo: repo));

      final signUp = find.text('Sign up');
      await tester.ensureVisible(signUp);
      await tester.tap(signUp);
      await tester.pumpAndSettle();
      expect(find.text('REGISTER'), findsOneWidget);

      // back to login via a fresh pump
      await tester.pumpWidget(_appWith(const LoginScreen(), repo: repo));
      final forgot = find.text('Forgot password?');
      await tester.ensureVisible(forgot);
      await tester.tap(forgot);
      await tester.pumpAndSettle();
      expect(find.text('FORGOT'), findsOneWidget);
    });
  });
}
