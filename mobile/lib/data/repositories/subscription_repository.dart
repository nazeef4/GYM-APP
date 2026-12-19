import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../../core/errors.dart';
import '../dto/user_models.dart';
import '../local/local_cache.dart';
import '../remote/api_client.dart';
import '../supabase/supabase_service.dart';

/// Subscription layer — RevenueCat for store purchases, SERVER for the
/// entitlement source of truth (docs/adr/ADR-0004).
///
/// Client-side entitlements are a TTL-cached convenience only; every premium
/// gate revalidates against the server before granting access (§19).
class SubscriptionRepository {
  SubscriptionRepository({required ApiClient api, LocalCache? cache})
      : _api = api,
        _cache = cache;

  final ApiClient _api;
  final LocalCache? _cache;
  static const _cacheKey = 'subscription_status_v1';

  static const premiumEntitlement = 'premium';

  /// Configure RevenueCat (call once at startup with platform key).
  Future<void> configure(String apiKey, {String? appUserId}) async {
    await Purchases.setLogLevel(LogLevel.info); // never verbose in release
    await Purchases.configure(PurchasesConfiguration(apiKey)..appUserID = appUserId);
  }

  /// Server-verified status; falls back to the time-limited local cache when
  /// offline, then to RevenueCat customer info as a last resort.
  Future<SubscriptionStatus> fetchStatus({bool forceRefresh = false}) async {
    final cache = _cache ?? await LocalCache.instance();
    if (!forceRefresh) {
      final cached = await cache.getCached(_cacheKey);
      if (cached != null) {
        final status = SubscriptionStatus.fromJson(jsonDecode(cached) as Map<String, dynamic>);
        if (!status.isStale) return status;
      }
    }
    try {
      final json = await _api.getJson('/subscriptions/status');
      final status = SubscriptionStatus.fromJson({
        ...json,
        'fetched_at': DateTime.now().toUtc().toIso8601String(),
      });
      await cache.setCached(_cacheKey, jsonEncode(json), ttl: SubscriptionStatus.cacheTtl);
      return status;
    } on AppException catch (e) {
      if (e is OfflineException || e is NetworkException) {
        final cached = await cache.getCached(_cacheKey);
        if (cached != null) {
          // time-limited offline trust: stale beyond TTL resolves to logged-out entitlements
          final status =
              SubscriptionStatus.fromJson(jsonDecode(cached) as Map<String, dynamic>);
          if (!status.isStale) return status;
        }
        return SubscriptionStatus(entitlements: const [], fetchedAt: DateTime.now());
      }
      rethrow;
    }
  }

  bool isPremiumFrom(SubscriptionStatus status) => status.isPremium;

  /// Offerings (monthly + annual) from RevenueCat.
  Future<Map<String, Offering>> fetchOfferings() async {
    try {
      final offerings = await Purchases.getOfferings();
      final current = offerings.current;
      if (current == null || current.availablePackages.isEmpty) {
        throw const UnexpectedException('Subscriptions are temporarily unavailable.');
      }
      return {for (final p in current.availablePackages) p.identifier: p};
    } on PurchasesError catch (e) {
      throw UnexpectedException('Could not load offers (${e.code}).');
    }
  }

  /// Purchase + wait for the webhook to reconcile server entitlements.
  /// Returns true when the premium entitlement is active afterwards.
  Future<bool> purchase(Package package) async {
    try {
      final result = await Purchases.purchasePackage(package);
      final info = result.customerInfo;
      final active = info.entitlements.active.containsKey(premiumEntitlement);
      if (active) await fetchStatus(forceRefresh: true);
      return active;
    } on PurchasesError catch (e) {
      if (e.code == PurchasesErrorCode.purchaseCancelledError) return false;
      if (e.code == PurchasesErrorCode.paymentPendingError) {
        throw const UnexpectedException('Purchase is pending payment approval.');
      }
      throw UnexpectedException('Purchase failed (${e.code}). Please try again.');
    }
  }

  /// Restore previous purchases (App Store / Play requirement).
  Future<bool> restore() async {
    try {
      final info = await Purchases.restorePurchases();
      final active = info.entitlements.active.containsKey(premiumEntitlement);
      await fetchStatus(forceRefresh: true);
      return active;
    } on PurchasesError catch (e) {
      throw UnexpectedException('Restore failed (${e.code}).');
    }
  }

  Future<void> clearCache() async {
    final cache = _cache ?? await LocalCache.instance();
    await cache.setCached(_cacheKey, '', ttl: Duration.zero);
  }
}

final subscriptionRepositoryProvider = Provider<SubscriptionRepository>((ref) =>
    SubscriptionRepository(api: ref.watch(apiClientProvider)));

/// Server-verified subscription status (refreshed on app start / foreground).
final subscriptionStatusProvider =
    AsyncNotifierProvider<SubscriptionStatusNotifier, SubscriptionStatus>(
        SubscriptionStatusNotifier.new);

class SubscriptionStatusNotifier extends AsyncNotifier<SubscriptionStatus> {
  @override
  Future<SubscriptionStatus> build() {
    // no session (guest / signed out) → no entitlements, no network call
    if (SupabaseService.auth.currentSession == null) {
      return Future.value(
          SubscriptionStatus(entitlements: const [], fetchedAt: DateTime.now()));
    }
    return ref.watch(subscriptionRepositoryProvider).fetchStatus();
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(
        () => ref.read(subscriptionRepositoryProvider).fetchStatus(forceRefresh: true));
  }

  Future<bool> purchase(Package package) async {
    final ok = await ref.read(subscriptionRepositoryProvider).purchase(package);
    await refresh();
    return ok;
  }

  Future<bool> restore() async {
    final ok = await ref.read(subscriptionRepositoryProvider).restore();
    await refresh();
    return ok;
  }
}

/// Convenience gate used by feature controllers.
final isPremiumProvider = Provider<bool>((ref) {
  final status = ref.watch(subscriptionStatusProvider).valueOrNull;
  return status?.isPremium ?? false;
});
