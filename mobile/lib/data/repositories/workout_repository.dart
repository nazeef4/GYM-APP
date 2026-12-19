import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthException;
import 'package:uuid/uuid.dart';

import '../../core/errors.dart';
import '../dto/exercise_models.dart';
import '../dto/workout_models.dart';
import 'content_repository.dart';
import '../local/local_cache.dart';
import '../supabase/supabase_service.dart';

/// Workout plans, sessions, sets, history — all RLS-scoped to the caller.
class WorkoutRepository {
  WorkoutRepository({SupabaseClient? db, LocalCache? cache})
      : _db = db ?? SupabaseService.client,
        _cache = cache;

  final SupabaseClient _db;
  final LocalCache? _cache;

  static const _planSelect = '''
        *,
        workout_plan_exercises(
          *, exercises(slug, name, thumbnail_url)
        )
      ''';

  // ----------------------------------------------------------------- plans --
  Future<List<WorkoutPlan>> fetchPlans() async {
    try {
      final rows = await _db
          .from('workout_plans')
          .select(_planSelect)
          .isFilter('deleted_at', null)
          .order('sort_order');
      return (rows as List<dynamic>)
          .map((r) => WorkoutPlan.fromJson(r as Map<String, dynamic>))
          .toList(growable: false);
    } catch (e) {
      throw mapException(e, context: 'loading plans');
    }
  }

  Future<WorkoutPlan> createPlan({
    required String name,
    String? description,
    String? templateKey,
    List<PlanExercise>? initialExercises,
  }) async {
    try {
      final userId = SupabaseService.auth.currentUser?.id;
      if (userId == null) throw const AuthException('Sign in to save plans.');
      final inserted = await _db
          .from('workout_plans')
          .insert({
            'user_id': userId,
            'name': name.trim(),
            'description': description,
            'template_key': templateKey,
          })
          .select('id')
          .single();
      final planId = inserted['id'] as String;
      if (initialExercises != null && initialExercises.isNotEmpty) {
        await _db.from('workout_plan_exercises').insert([
          for (final (i, ex) in initialExercises.indexed)
            {
              'plan_id': planId,
              'exercise_id': ex.exerciseId,
              'sort_order': i,
              'target_sets': ex.targetSets,
              'target_reps': ex.targetReps,
              'target_weight_kg': ex.targetWeightKg,
              'rest_seconds': ex.restSeconds,
            }
        ]);
      }
      return (await fetchPlans()).firstWhere((p) => p.id == planId);
    } catch (e) {
      throw mapException(e, context: 'creating plan');
    }
  }

  Future<void> renamePlan(String planId, {required String name, String? description}) async {
    try {
      await _db
          .from('workout_plans')
          .update({'name': name.trim(), 'description': description}).eq('id', planId);
    } catch (e) {
      throw mapException(e, context: 'updating plan');
    }
  }

  Future<void> deletePlan(String planId) async {
    try {
      await _db.from('workout_plans').update({'deleted_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', planId);
    } catch (e) {
      throw mapException(e, context: 'deleting plan');
    }
  }

  Future<WorkoutPlan> duplicatePlan(String planId) async {
    final plans = await fetchPlans();
    final source = plans.firstWhere((p) => p.id == planId);
    return createPlan(
      name: '${source.name} (copy)',
      description: source.description,
      initialExercises: source.exercises,
    );
  }

  Future<void> replacePlanExercises(String planId, List<PlanExercise> exercises) async {
    try {
      await _db.from('workout_plan_exercises').delete().eq('plan_id', planId);
      if (exercises.isEmpty) return;
      await _db.from('workout_plan_exercises').insert([
        for (final (i, ex) in exercises.indexed)
          {
            'plan_id': planId,
            'exercise_id': ex.exerciseId,
            'sort_order': i,
            'target_sets': ex.targetSets,
            'target_reps': ex.targetReps,
            'target_weight_kg': ex.targetWeightKg,
            'rest_seconds': ex.restSeconds,
          }
      ]);
    } catch (e) {
      throw mapException(e, context: 'updating plan exercises');
    }
  }

  // -------------------------------------------------------------- sessions --
  Future<WorkoutSession> startSession({
    required String title,
    String? planId,
    required List<String> exerciseIds,
  }) async {
    try {
      final userId = SupabaseService.auth.currentUser?.id;
      if (userId == null) throw const AuthException('Sign in to track workouts.');
      final inserted = await _db
          .from('workout_sessions')
          .insert({'user_id': userId, 'title': title, 'plan_id': planId})
          .select('id')
          .single();
      final sessionId = inserted['id'] as String;
      await _db.from('workout_session_exercises').insert([
        for (final (i, id) in exerciseIds.indexed)
          {'session_id': sessionId, 'exercise_id': id, 'sort_order': i}
      ]);
      return await fetchSession(sessionId);
    } catch (e) {
      throw mapException(e, context: 'starting workout');
    }
  }

  Future<WorkoutSession> fetchSession(String sessionId) async {
    try {
      final rows = await _db.from('workout_sessions').select('''
            *,
            workout_session_exercises(
              *, exercises(slug, name, rest_seconds), workout_sets(*)
            )
          ''').eq('id', sessionId).limit(1);
      if (rows.isEmpty) throw const NotFoundException('Workout not found.');
      return WorkoutSession.fromJson((rows as List).first as Map<String, dynamic>);
    } catch (e) {
      throw mapException(e, context: 'loading workout');
    }
  }

  /// Record a completed set. Offline-capable: queued in SQLite when the
  /// network call fails, then flushed by [syncOfflineSets] (idempotent via
  /// client_uuid).
  Future<SetEntry> recordSet({
    required String sessionExerciseId,
    required int setNumber,
    required int reps,
    required double weightKg,
    bool isWarmup = false,
  }) async {
    final clientUuid = const Uuid().v4();
    final entry = SetEntry(
      setNumber: setNumber,
      reps: reps,
      weightKg: weightKg,
      isWarmup: isWarmup,
      completedAt: DateTime.now(),
      clientUuid: clientUuid,
    );
    try {
      await _db.from('workout_sets').insert({
        'session_exercise_id': sessionExerciseId,
        'set_number': setNumber,
        'reps': reps,
        'weight_kg': weightKg,
        'is_warmup': isWarmup,
        'client_uuid': clientUuid,
      });
      return entry;
    } catch (e) {
      final cache = _cache ?? await LocalCache.instance();
      await cache.queueOfflineSet(
        clientUuid: clientUuid,
        sessionExerciseId: sessionExerciseId,
        setNumber: setNumber,
        reps: reps,
        weightKg: weightKg,
        isWarmup: isWarmup,
      );
      // offline — the set is durably queued and will sync automatically
      return entry;
    }
  }

  /// Flush the offline queue. Safe to call repeatedly (server unique index on
  /// client_uuid makes retries idempotent).
  Future<int> syncOfflineSets() async {
    final cache = _cache ?? await LocalCache.instance();
    final pending = await cache.pendingOfflineSets();
    if (pending.isEmpty) return 0;
    final synced = <String>[];
    for (final row in pending) {
      try {
        await _db.from('workout_sets').insert({
          'session_exercise_id': row['session_exercise_id'],
          'set_number': row['set_number'],
          'reps': row['reps'],
          'weight_kg': row['weight_kg'],
          'is_warmup': (row['is_warmup'] as int) == 1,
          'client_uuid': row['client_uuid'],
        });
        synced.add(row['client_uuid'] as String);
      } catch (_) {
        break; // still offline — keep the remainder queued
      }
    }
    await cache.markSynced(synced);
    return synced.length;
  }

  Future<void> pauseSession(String sessionId) =>
      _updateSession(sessionId, {'status': 'paused'});

  Future<void> resumeSession(String sessionId) =>
      _updateSession(sessionId, {'status': 'active'});

  /// Completes the session server-side: RPC computes duration, volume
  /// (Σ reps×weight, warmups excluded) and writes workout_history atomically.
  Future<WorkoutHistoryEntry> completeSession(String sessionId) async {
    try {
      final res = await _db.rpc<dynamic>('complete_session', params: {'p_session_id': sessionId});
      final json = res is Map ? Map<String, dynamic>.from(res) : (res as List).first as Map<String, dynamic>;
      return WorkoutHistoryEntry.fromJson(json);
    } catch (e) {
      throw mapException(e, context: 'finishing workout');
    }
  }

  Future<void> abandonSession(String sessionId) =>
      _updateSession(sessionId, {'status': 'abandoned'});

  Future<void> _updateSession(String sessionId, Map<String, dynamic> patch) async {
    try {
      await _db.from('workout_sessions').update(patch).eq('id', sessionId);
    } catch (e) {
      throw mapException(e, context: 'updating workout');
    }
  }

  Future<void> deleteSet(String setId) async {
    try {
      await _db.from('workout_sets').delete().eq('id', setId);
    } catch (e) {
      throw mapException(e, context: 'deleting set');
    }
  }

  // --------------------------------------------------------------- history --
  Future<List<WorkoutHistoryEntry>> fetchHistory({int limit = 60}) async {
    try {
      final rows = await _db
          .from('workout_history')
          .select()
          .order('workout_date', ascending: false)
          .limit(limit);
      return (rows as List<dynamic>)
          .map((r) => WorkoutHistoryEntry.fromJson(r as Map<String, dynamic>))
          .toList(growable: false);
    } catch (e) {
      throw mapException(e, context: 'loading history');
    }
  }

  /// Previous performance for one exercise — shown as "last time" compare.
  Future<List<SetEntry>> previousSetsForExercise(String exerciseId) async {
    try {
      final rows = await _db
          .from('workout_session_exercises')
          .select('workout_sets(*)')
          .eq('exercise_id', exerciseId)
          .order('created_at', ascending: false)
          .limit(1);
      if (rows.isEmpty) return const [];
      final sets = ((rows as List).first as Map<String, dynamic>)['workout_sets'] as List? ?? const [];
      return sets.map((s) => SetEntry.fromJson(s as Map<String, dynamic>)).toList();
    } catch (_) {
      return const [];
    }
  }
}

final workoutRepositoryProvider = Provider<WorkoutRepository>((ref) => WorkoutRepository());

final workoutPlansProvider = FutureProvider<List<WorkoutPlan>>((ref) async {
  final repo = ref.watch(workoutRepositoryProvider);
  final plans = await repo.fetchPlans();
  await _ensureTemplates(ref, repo, plans);
  return plans;
});

final workoutHistoryProvider = FutureProvider<List<WorkoutHistoryEntry>>((ref) =>
    ref.watch(workoutRepositoryProvider).fetchHistory());

/// Suggested template plans (customizable) — created once per user on first
/// visit to the plans screen (user-owned rows; see docs/DATABASE_SCHEMA.md).
const _templates = <Map<String, Object>>[
  {'key': 'push_day', 'name': 'Push Day', 'slugs': [
    'barbell-bench-press', 'overhead-press', 'lateral-raise', 'triceps-pushdown', 'plank']},
  {'key': 'pull_day', 'name': 'Pull Day', 'slugs': [
    'pull-up', 'barbell-row', 'face-pull', 'dumbbell-curl', 'russian-twist']},
  {'key': 'leg_day', 'name': 'Leg Day', 'slugs': [
    'barbell-squat', 'romanian-deadlift', 'leg-curl', 'calf-bridge']},
  {'key': 'upper_body', 'name': 'Upper Body', 'slugs': [
    'barbell-bench-press', 'barbell-row', 'overhead-press', 'lat-pulldown', 'dumbbell-curl']},
  {'key': 'lower_body', 'name': 'Lower Body', 'slugs': [
    'barbell-squat', 'leg-press', 'romanian-deadlift', 'walking-lunge', 'calf-raise']},
  {'key': 'full_body', 'name': 'Full Body', 'slugs': [
    'barbell-squat', 'barbell-bench-press', 'barbell-row', 'overhead-press', 'plank']},
  {'key': 'beginner', 'name': 'Beginner Program', 'slugs': [
    'push-up', 'lat-pulldown', 'leg-press', 'dumbbell-curl', 'plank']},
  {'key': 'strength', 'name': 'Strength Program', 'slugs': [
    'barbell-squat', 'deadlift', 'barbell-bench-press', 'overhead-press', 'barbell-row']},
  {'key': 'hypertrophy', 'name': 'Hypertrophy Program', 'slugs': [
    'incline-dumbbell-press', 'lat-pulldown', 'leg-press', 'dumbbell-curl', 'triceps-pushdown']},
];

Future<void> _ensureTemplates(Ref ref, WorkoutRepository repo, List<WorkoutPlan> existing) async {
  final have = existing.map((p) => p.templateKey).whereType<String>().toSet();
  final missing = _templates.where((t) => !have.contains(t['key'])).toList();
  if (missing.isEmpty) return;
  final content = ref.read(contentRepositoryProvider);
  final all = await content.fetchExercises(const ExerciseFilter(pageSize: 100));
  final bySlug = {for (final e in all.exercises) e.slug: e};
  for (final t in missing) {
    final slugs = (t['slugs'] as List).cast<String>();
    final initial = <PlanExercise>[
      for (final slug in slugs)
        if (bySlug.containsKey(slug))
          PlanExercise(
            id: '',
            exerciseId: bySlug[slug]!.id,
            exerciseSlug: slug,
            exerciseName: bySlug[slug]!.name,
            sortOrder: 0,
            targetSets: bySlug[slug]!.recommendedSets,
            targetReps: bySlug[slug]!.recommendedReps,
            restSeconds: bySlug[slug]!.restSeconds,
          ),
    ];
    try {
      await repo.createPlan(
        name: t['name'] as String,
        templateKey: t['key'] as String,
        initialExercises: initial,
      );
    } catch (_) {
      // template creation is best-effort; user can create plans manually
    }
  }
}
