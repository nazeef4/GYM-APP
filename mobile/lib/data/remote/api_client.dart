import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show GoTrueClient, SupabaseClient;

import '../../core/env.dart';
import '../../core/errors.dart';
import '../supabase/supabase_service.dart';

/// Dio-based REST client for versioned edge-function endpoints (/v1/...).
/// PostgREST table access goes through the Supabase SDK (RLS-scoped); Dio is
/// used for custom business endpoints (subscriptions, dashboard, admin-api).
class ApiClient {
  ApiClient({Dio? dio, SupabaseClient? authClient})
      : _dio = dio ?? Dio(),
        _auth = authClient?.auth ?? SupabaseService.auth {
    _dio.options = BaseOptions(
      baseUrl: '${Env.apiBaseUrl}/v1',
      connectTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(seconds: 20),
      headers: {'content-type': 'application/json'},
    );
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = _auth.currentSession?.accessToken;
        if (token != null) options.headers['authorization'] = 'Bearer $token';
        handler.next(options);
      },
      onError: (e, handler) {
        final mapped = _mapDioError(e);
        handler.next(
          DioException(
            requestOptions: e.requestOptions,
            response: e.response,
            type: e.type,
            error: mapped,
            stackTrace: e.stackTrace,
          ),
        );
      },
    ));
  }

  final Dio _dio;
  final GoTrueClient _auth;

  Dio get dio => _dio;

  Future<Map<String, dynamic>> getJson(String path, {Map<String, dynamic>? query}) async {
    final res = await _dio.get<Map<String, dynamic>>(path, queryParameters: query);
    return res.data ?? const {};
  }

  Future<Map<String, dynamic>> postJson(String path, {Object? body, Map<String, dynamic>? query}) async {
    final res = await _dio.post<Map<String, dynamic>>(path, data: body, queryParameters: query);
    return res.data ?? const {};
  }

  Future<Map<String, dynamic>> patchJson(String path, {Object? body}) async {
    final res = await _dio.patch<Map<String, dynamic>>(path, data: body);
    return res.data ?? const {};
  }

  Future<void> delete(String path) => _dio.delete<void>(path);

  static AppException _mapDioError(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
        return const OfflineException('No connection. Check your network and retry.');
      case DioExceptionType.badResponse:
        final code = e.response?.statusCode ?? 0;
        final message = _serverMessage(e.response?.data) ?? 'Request failed.';
        if (code == 401) return AuthException(message, code: 'unauthorized');
        if (code == 403) return const PermissionDeniedException();
        if (code == 404) return NotFoundException(message);
        if (code == 402 || message.contains('premium')) return const PremiumRequiredException();
        if (code == 429) return NetworkException('Too many attempts. Please wait and retry.', statusCode: code);
        if (code >= 500) return NetworkException('Server error. Please try again later.', statusCode: code);
        return NetworkException(message, statusCode: code);
      default:
        return const UnexpectedException();
    }
  }

  static String? _serverMessage(Object? data) {
    if (data is Map<String, dynamic>) {
      final msg = data['message'] ?? data['error_description'] ?? data['error'];
      if (msg is String && msg.isNotEmpty) return msg;
    }
    return null;
  }
}

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient());
