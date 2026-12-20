import 'package:equatable/equatable.dart';

class PlanExercise extends Equatable {
  const PlanExercise({
    required this.id,
    required this.exerciseId,
    required this.exerciseSlug,
    required this.exerciseName,
    required this.sortOrder,
    required this.targetSets,
    required this.targetReps,
    required this.restSeconds,
    this.targetWeightKg,
    this.notes,
    this.thumbnailUrl,
  });

  final String id;
  final String exerciseId;
  final String exerciseSlug;
  final String exerciseName;
  final int sortOrder;
  final int targetSets;
  final int targetReps;
  final int restSeconds;
  final double? targetWeightKg;
  final String? notes;
  final String? thumbnailUrl;

  factory PlanExercise.fromJson(Map<String, dynamic> json) {
    final ex = json['exercises'] as Map<String, dynamic>?;
    return PlanExercise(
      id: json['id'] as String,
      exerciseId: json['exercise_id'] as String,
      exerciseSlug: ex?['slug'] as String? ?? '',
      exerciseName: ex?['name'] as String? ?? 'Exercise',
      sortOrder: json['sort_order'] as int? ?? 0,
      targetSets: json['target_sets'] as int? ?? 3,
      targetReps: json['target_reps'] as int? ?? 10,
      restSeconds: json['rest_seconds'] as int? ?? 60,
      targetWeightKg: (json['target_weight_kg'] as num?)?.toDouble(),
      notes: json['notes'] as String?,
      thumbnailUrl: ex?['thumbnail_url'] as String?,
    );
  }

  PlanExercise copyWith({int? sortOrder, int? targetSets, int? targetReps, int? restSeconds, double? targetWeightKg}) =>
      PlanExercise(
        id: id,
        exerciseId: exerciseId,
        exerciseSlug: exerciseSlug,
        exerciseName: exerciseName,
        sortOrder: sortOrder ?? this.sortOrder,
        targetSets: targetSets ?? this.targetSets,
        targetReps: targetReps ?? this.targetReps,
        restSeconds: restSeconds ?? this.restSeconds,
        targetWeightKg: targetWeightKg ?? this.targetWeightKg,
        notes: notes,
        thumbnailUrl: thumbnailUrl,
      );

  @override
  List<Object?> get props => [id, sortOrder, targetSets, targetReps, targetWeightKg];
}

class WorkoutPlan extends Equatable {
  const WorkoutPlan({
    required this.id,
    required this.name,
    required this.exercises,
    this.description,
    this.templateKey,
    this.isPremium = false,
  });

  final String id;
  final String name;
  final String? description;
  final String? templateKey;
  final bool isPremium;
  final List<PlanExercise> exercises;

  factory WorkoutPlan.fromJson(Map<String, dynamic> json) => WorkoutPlan(
        id: json['id'] as String,
        name: json['name'] as String,
        description: json['description'] as String?,
        templateKey: json['template_key'] as String?,
        isPremium: json['is_premium'] as bool? ?? false,
        exercises: (json['workout_plan_exercises'] as List<dynamic>? ?? const [])
            .map((e) => PlanExercise.fromJson(e as Map<String, dynamic>))
            .toList()
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)),
      );

  @override
  List<Object?> get props => [id, name, exercises];
}

class SetEntry extends Equatable {
  const SetEntry({
    required this.setNumber,
    required this.reps,
    required this.weightKg,
    this.id,
    this.isWarmup = false,
    this.completedAt,
    this.clientUuid,
  });

  /// Server id (null for offline-queued rows until synced).
  final String? id;
  final int setNumber;
  final int reps;
  final double weightKg;
  final bool isWarmup;
  final DateTime? completedAt;
  final String? clientUuid;

  factory SetEntry.fromJson(Map<String, dynamic> json) => SetEntry(
        id: json['id'] as String?,
        setNumber: json['set_number'] as int,
        reps: json['reps'] as int,
        weightKg: (json['weight_kg'] as num?)?.toDouble() ?? 0,
        isWarmup: json['is_warmup'] as bool? ?? false,
        completedAt: json['completed_at'] == null ? null : DateTime.parse(json['completed_at'] as String),
        clientUuid: json['client_uuid'] as String?,
      );

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        'set_number': setNumber,
        'reps': reps,
        'weight_kg': weightKg,
        'is_warmup': isWarmup,
        'client_uuid': clientUuid,
      };

  /// Tonnage contribution of this set: reps × weight (kg).
  /// Documented formula (docs/DATABASE_SCHEMA.md): warm-up sets excluded.
  double get volume => isWarmup ? 0 : reps * weightKg;

  @override
  List<Object?> get props => [id, setNumber, reps, weightKg, isWarmup, clientUuid];
}

class SessionExercise extends Equatable {
  const SessionExercise({
    required this.id,
    required this.exerciseId,
    required this.exerciseSlug,
    required this.exerciseName,
    required this.sortOrder,
    this.sets = const [],
    this.restSeconds = 60,
  });

  final String id;
  final String exerciseId;
  final String exerciseSlug;
  final String exerciseName;
  final int sortOrder;
  final List<SetEntry> sets;

  /// Rest between sets — from the joined exercise row (default 60s).
  final int restSeconds;

  factory SessionExercise.fromJson(Map<String, dynamic> json) {
    final ex = json['exercises'] as Map<String, dynamic>?;
    return SessionExercise(
      id: json['id'] as String,
      exerciseId: json['exercise_id'] as String,
      exerciseSlug: ex?['slug'] as String? ?? '',
      exerciseName: ex?['name'] as String? ?? 'Exercise',
      sortOrder: json['sort_order'] as int? ?? 0,
      restSeconds: (ex?['rest_seconds'] as num?)?.toInt() ?? 60,
      sets: (json['workout_sets'] as List<dynamic>? ?? const [])
          .map((e) => SetEntry.fromJson(e as Map<String, dynamic>))
          .toList()
        ..sort((a, b) => a.setNumber.compareTo(b.setNumber)),
    );
  }

  SessionExercise copyWith({List<SetEntry>? sets}) => SessionExercise(
        id: id,
        exerciseId: exerciseId,
        exerciseSlug: exerciseSlug,
        exerciseName: exerciseName,
        sortOrder: sortOrder,
        sets: sets ?? this.sets,
      );

  @override
  List<Object?> get props => [id, sets];
}

class WorkoutSession extends Equatable {
  const WorkoutSession({
    required this.id,
    required this.title,
    required this.status,
    required this.startedAt,
    required this.exercises,
    this.finishedAt,
    this.durationSeconds,
  });

  final String id;
  final String title;
  final String status; // active | paused | completed | abandoned
  final DateTime startedAt;
  final DateTime? finishedAt;
  final int? durationSeconds;
  final List<SessionExercise> exercises;

  factory WorkoutSession.fromJson(Map<String, dynamic> json) => WorkoutSession(
        id: json['id'] as String,
        title: json['title'] as String,
        status: json['status'] as String,
        startedAt: DateTime.parse(json['started_at'] as String),
        finishedAt: json['finished_at'] == null ? null : DateTime.parse(json['finished_at'] as String),
        durationSeconds: json['duration_seconds'] as int?,
        exercises: (json['workout_session_exercises'] as List<dynamic>? ?? const [])
            .map((e) => SessionExercise.fromJson(e as Map<String, dynamic>))
            .toList()
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)),
      );

  /// Replace the set list of one exercise (optimistic local update after
  /// logging a set; a refetch reconciles with the server).
  WorkoutSession withUpdatedSets(String sessionExerciseId, List<SetEntry> sets) =>
      WorkoutSession(
        id: id,
        title: title,
        status: status,
        startedAt: startedAt,
        finishedAt: finishedAt,
        durationSeconds: durationSeconds,
        exercises: [
          for (final e in exercises)
            e.id == sessionExerciseId ? e.copyWith(sets: sets) : e,
        ],
      );

  @override
  List<Object?> get props => [id, status, exercises];
}

class WorkoutHistoryEntry extends Equatable {
  const WorkoutHistoryEntry({
    required this.id,
    required this.sessionId,
    required this.workoutDate,
    required this.title,
    required this.durationSeconds,
    required this.totalVolumeKg,
    required this.setCount,
    required this.exerciseCount,
    required this.muscleSlugs,
  });

  final String id;
  final String sessionId;
  final DateTime workoutDate;
  final String title;
  final int durationSeconds;
  final double totalVolumeKg;
  final int setCount;
  final int exerciseCount;
  final List<String> muscleSlugs;

  factory WorkoutHistoryEntry.fromJson(Map<String, dynamic> json) => WorkoutHistoryEntry(
        id: json['id'] as String,
        sessionId: json['session_id'] as String,
        workoutDate: DateTime.parse(json['workout_date'] as String),
        title: json['title'] as String,
        durationSeconds: json['duration_seconds'] as int? ?? 0,
        totalVolumeKg: (json['total_volume_kg'] as num?)?.toDouble() ?? 0,
        setCount: json['set_count'] as int? ?? 0,
        exerciseCount: json['exercise_count'] as int? ?? 0,
        muscleSlugs: (json['muscle_slug_snapshot'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
      );

  @override
  List<Object?> get props => [id, workoutDate, title, totalVolumeKg];
}

/// Pure calculator for training volume — documented formula:
/// volume = Σ(reps × weight_kg) over completed, non-warmup sets.
abstract final class VolumeCalculator {
  static double total(Iterable<SetEntry> sets) =>
      sets.fold(0.0, (sum, s) => sum + s.volume);

  static double sessionTotal(Iterable<SessionExercise> exercises) =>
      exercises.fold(0.0, (sum, e) => sum + total(e.sets));
}
