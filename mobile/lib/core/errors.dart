import 'package:dio/dio.dart';

/// Unified error model. Repositories never leak raw exceptions to the UI;
/// they throw [AppException] subtypes which map to user-facing messages.
sealed class AppException implements Exception {
  const AppException(this.message, {this.code, this.cause});

  final String message;
  final String? code;
  final Object? cause;

  @override
  String toString() => '$runtimeType($code): $message';
}

/// Network / API failures.
class NetworkException extends AppException {
  const NetworkException(super.message, {super.code, super.cause, this.statusCode});
  final int? statusCode;
}

/// Offline (no connectivity or request timed out while offline).
class OfflineException extends AppException {
  const OfflineException([super.message = 'You are offline. Showing cached data.']);
}

/// Authentication failures (bad credentials, expired session, unconfirmed).
class AuthException extends AppException {
  const AuthException(super.message, {super.code, super.cause});
}

/// RLS / authorization rejection from the backend.
class PermissionDeniedException extends AppException {
  const PermissionDeniedException([super.message = 'You do not have access to this resource.']);
}

/// Premium content requires an active entitlement.
class PremiumRequiredException extends AppException {
  const PremiumRequiredException()
      : super('This content requires a Premium subscription.', code: 'premium_required');
}

/// Validation failures raised client-side before a request is sent.
class ValidationException extends AppException {
  const ValidationException(super.message, {super.code});
}

/// Not found.
class NotFoundException extends AppException {
  const NotFoundException(super.message, {super.code});
}

/// Unexpected failure — logged to Crashlytics, generic message to the user.
class UnexpectedException extends AppException {
  const UnexpectedException([
    String message = 'Something went wrong. Please try again.',
    Object? cause,
  ]) : super(message, cause: cause);
}

/// Maps low-level exceptions to [AppException] at repository boundaries.
AppException mapException(Object e, {String? context}) {
  if (e is AppException) return e;
  // ApiClient's interceptor pre-classifies Dio failures into AppException.
  if (e is DioException && e.error is AppException) return e.error as AppException;
  // Anything else is unexpected.
  return UnexpectedException(
    'Something went wrong${context != null ? ' while $context' : ''}. Please try again.',
    e,
  );
}
