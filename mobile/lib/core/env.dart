/// Environment configuration supplied at build time via
/// `flutter run --dart-define-from-file=env/<env>.json`.
///
/// Only publishable values live here (Supabase URL + anon key are designed to
/// be public; RLS is the authorization boundary). Service-role keys, payment
/// secrets and admin credentials NEVER appear in the app — see
/// docs/SECURITY_POLICY.md.
class Env {
  const Env._();

  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const String revenueCatApiKeyAndroid =
      String.fromEnvironment('REVENUECAT_API_KEY_ANDROID');
  static const String revenueCatApiKeyIos =
      String.fromEnvironment('REVENUECAT_API_KEY_IOS');
  static const String name = String.fromEnvironment('ENV_NAME', defaultValue: 'dev');
  static const String apiBaseUrl =
      String.fromEnvironment('API_BASE_URL', defaultValue: 'https://api.flexanatomy.app');

  static bool get isProduction => name == 'prod';

  /// Fail fast in debug if the environment file was not supplied.
  static void assertConfigured() {
    assert(() {
      if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
        throw StateError(
          'SUPABASE_URL / SUPABASE_ANON_KEY missing. '
          'Run with --dart-define-from-file=env/dev.json',
        );
      }
      return true;
    }());
  }
}
