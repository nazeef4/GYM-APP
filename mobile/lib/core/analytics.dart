import 'package:flutter/foundation.dart';

/// Product analytics (PostHog-backed when ANALYTICS_KEY is configured via
/// --dart-define). Events carry NO health values or personal data — only the
/// event names whitelisted in docs/PRD.md §7.
class Analytics {
  Analytics._();

  static String _key = const String.fromEnvironment('ANALYTICS_KEY');
  static void Function(String event, Map<String, Object?> props)? _sink;
  static final List<(String, Map<String, Object?>)> buffer = [];

  /// Wire a real backend (PostHog) at startup when a key is present.
  static void configure({required String? apiKey, void Function(String, Map<String, Object?>)? sink}) {
    _key = apiKey ?? _key;
    _sink = sink;
    if (_key.isNotEmpty) {
      debugPrint('analytics: enabled');
    }
  }

  /// Capture a whitelisted product event.
  static void capture(String event, {Map<String, Object?> properties = const {}}) {
    if (!_isWhitelisted(event)) {
      debugPrint('analytics: dropped non-whitelisted event $event');
      return;
    }
    buffer.add((event, properties));
    if (buffer.length > 200) buffer.removeAt(0);
    _sink?.call(event, properties);
    if (kDebugMode) debugPrint('analytics: $event $properties');
  }

  static const _whitelist = {
    'user_registered',
    'onboarding_completed',
    'anatomy_viewed',
    'muscle_selected',
    'exercise_viewed',
    'tutorial_started',
    'tutorial_completed',
    'workout_started',
    'workout_completed',
    'workout_saved',
    'subscription_viewed',
    'subscription_purchased',
    'subscription_cancelled',
  };

  static bool _isWhitelisted(String event) => _whitelist.contains(event);
}
