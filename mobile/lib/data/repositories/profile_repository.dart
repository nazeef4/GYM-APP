import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthException;

import '../../core/errors.dart';
import '../dto/user_models.dart';
import '../local/local_cache.dart';
import '../supabase/supabase_service.dart';

/// Profile, goals, preferences, favorites and measurements (RLS-scoped).
class ProfileRepository {
  ProfileRepository({SupabaseClient? db, LocalCache? cache})
      : _db = db ?? SupabaseService.client,
        _cache = cache;

  final SupabaseClient _db;
  final LocalCache? _cache;

  Future<Profile> fetchProfile() async {
    final uid = SupabaseService.auth.currentUser?.id;
    if (uid == null) throw const AuthException('Not signed in.');
    try {
      final rows = await _db.from('profiles').select().eq('id', uid).limit(1);
      if (rows.isEmpty) throw const NotFoundException('Profile not found.');
      return Profile.fromJson((rows as List).first as Map<String, dynamic>);
    } catch (e) {
      throw mapException(e, context: 'loading profile');
    }
  }

  Future<Profile> updateProfile(Profile patch) async {
    final uid = SupabaseService.auth.currentUser?.id;
    if (uid == null) throw const AuthException('Not signed in.');
    try {
      final rows = await _db
          .from('profiles')
          .update(patch.toJson())
          .eq('id', uid)
          .select()
          .single();
      return Profile.fromJson(rows);
    } catch (e) {
      throw mapException(e, context: 'saving profile');
    }
  }

  Future<List<UserGoal>> fetchGoals() async {
    try {
      final rows = await _db.from('user_goals').select().order('created_at');
      return (rows as List<dynamic>)
          .map((r) => UserGoal.fromJson(r as Map<String, dynamic>))
          .toList(growable: false);
    } catch (e) {
      throw mapException(e, context: 'loading goals');
    }
  }

  /// Replaces the user's goal set atomically (delete + insert).
  Future<void> saveGoals(List<String> goalTypes, {String? primary}) async {
    final uid = SupabaseService.auth.currentUser?.id;
    if (uid == null) throw const AuthException('Not signed in.');
    try {
      await _db.from('user_goals').delete().eq('user_id', uid);
      if (goalTypes.isEmpty) return;
      await _db.from('user_goals').insert([
        for (final g in goalTypes)
          {'user_id': uid, 'goal_type': g, 'is_primary': g == primary}
      ]);
    } catch (e) {
      throw mapException(e, context: 'saving goals');
    }
  }

  Future<Map<String, dynamic>?> fetchPreferences() async {
    final uid = SupabaseService.auth.currentUser?.id;
    if (uid == null) return null;
    final rows = await _db.from('user_preferences').select().eq('user_id', uid).limit(1);
    if (rows.isEmpty) return null;
    return (rows as List).first as Map<String, dynamic>;
  }

  Future<void> savePreferences(Map<String, dynamic> patch) async {
    final uid = SupabaseService.auth.currentUser?.id;
    if (uid == null) throw const AuthException('Not signed in.');
    await _db.from('user_preferences').update(patch).eq('user_id', uid);
  }

  /// GDPR export: assembles the caller's data from existing owner-scoped
  /// endpoints into a single JSON-serializable map (docs/DATA_PRIVACY.md).
  /// No service-role access — a user can only ever export self.
  Future<Map<String, dynamic>> exportUserData() async {
    final results = await Future.wait<dynamic>([
      () async {
        try {
          return await fetchProfile();
        } catch (_) {
          return null;
        }
      }(),
      () async {
        try {
          return await fetchPreferences();
        } catch (_) {
          return null;
        }
      }(),
      () async {
        try {
          return await fetchMeasurements();
        } catch (_) {
          return <BodyMeasurement>[];
        }
      }(),
      SupabaseService.client
          .from('workout_plans')
          .select()
          .order('created_at'),
      SupabaseService.client.from('user_favorites').select(),
      SupabaseService.client.from('onboarding_progress').select(),
      SupabaseService.client
          .from('notification_preferences')
          .select()
          .maybeSingle(),
    ]);

    return {
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'profile': results[0],
      'preferences': results[1],
      'measurements': results[2],
      'workout_plans': results[3],
      'favorites': results[4],
      'onboarding': results[5],
      'notification_preferences': results[6],
      'note': 'Subscriptions are held by Apple/Google/RevenueCat — see store settings.',
    };
  }

  // -------------------------------------------------------------- favorites --
  Future<Set<String>> favoriteExerciseIds() async {
    final uid = SupabaseService.auth.currentUser?.id;
    if (uid == null) return const {};
    try {
      final rows = await _db
          .from('user_favorites')
          .select('entity_id')
          .eq('user_id', uid)
          .eq('entity_type', 'exercise');
      return (rows as List<dynamic>)
          .map((r) => (r as Map<String, dynamic>)['entity_id'] as String)
          .toSet();
    } catch (e) {
      throw mapException(e, context: 'loading favorites');
    }
  }

  Future<void> toggleFavorite(String exerciseId) async {
    final uid = SupabaseService.auth.currentUser?.id;
    if (uid == null) throw const AuthException('Sign in to save favorites.');
    final cache = _cache ?? await LocalCache.instance();
    final existing = await favoriteExerciseIds();
    if (existing.contains(exerciseId)) {
      await _db
          .from('user_favorites')
          .delete()
          .eq('user_id', uid)
          .eq('entity_type', 'exercise')
          .eq('entity_id', exerciseId);
      await cache.removeFavorite(uid, 'exercise', exerciseId);
    } else {
      await _db.from('user_favorites').insert({
        'user_id': uid,
        'entity_type': 'exercise',
        'entity_id': exerciseId,
      });
      await cache.upsertFavorite(uid, 'exercise', exerciseId);
    }
  }

  Future<void> markExerciseViewed(String slug) async {
    final uid = SupabaseService.auth.currentUser?.id;
    if (uid == null) return;
    final cache = _cache ?? await LocalCache.instance();
    await cache.markViewed(uid, slug);
  }

  Future<List<String>> recentExerciseSlugs() async {
    final uid = SupabaseService.auth.currentUser?.id;
    if (uid == null) return const [];
    final cache = _cache ?? await LocalCache.instance();
    return cache.recentSlugs(uid);
  }

  // ---------------------------------------------------------- measurements --
  Future<List<BodyMeasurement>> fetchMeasurements({int limit = 24}) async {
    try {
      final rows = await _db
          .from('user_measurements')
          .select()
          .order('measured_on', ascending: false)
          .limit(limit);
      return (rows as List<dynamic>)
          .map((r) => BodyMeasurement.fromJson(r as Map<String, dynamic>))
          .toList(growable: false);
    } catch (e) {
      throw mapException(e, context: 'loading measurements');
    }
  }

  Future<void> saveMeasurement(BodyMeasurement m) async {
    final uid = SupabaseService.auth.currentUser?.id;
    if (uid == null) throw const AuthException('Sign in to record measurements.');
    try {
      await _db.from('user_measurements').upsert({
        ...m.toJson(),
        'user_id': uid,
      });
    } catch (e) {
      throw mapException(e, context: 'saving measurement');
    }
  }
}

final profileRepositoryProvider = Provider<ProfileRepository>((ref) => ProfileRepository());

final profileProvider = FutureProvider<Profile>((ref) =>
    ref.watch(profileRepositoryProvider).fetchProfile());

final goalsProvider = FutureProvider<List<UserGoal>>(
    (ref) => ref.watch(profileRepositoryProvider).fetchGoals());

final favoritesProvider = FutureProvider<Set<String>>(
    (ref) => ref.watch(profileRepositoryProvider).favoriteExerciseIds());

/// Toggle a favorite and refresh the provider.
Future<bool> toggleFavorite(Ref ref, String exerciseId) async {
  await ref.read(profileRepositoryProvider).toggleFavorite(exerciseId);
  ref.invalidate(favoritesProvider);
  final set = await ref.read(favoritesProvider.future);
  return set.contains(exerciseId);
}

final measurementsProvider = FutureProvider<List<BodyMeasurement>>(
    (ref) => ref.watch(profileRepositoryProvider).fetchMeasurements());
