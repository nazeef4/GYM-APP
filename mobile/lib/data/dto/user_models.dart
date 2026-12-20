import 'package:equatable/equatable.dart';

class Profile extends Equatable {
  const Profile({
    required this.id,
    required this.displayName,
    required this.email,
    this.dateOfBirth,
    this.heightCm,
    this.weightKg,
    this.experienceLevel,
    this.trainingLocation,
    this.isGuest = false,
  });

  final String id;
  final String displayName;
  final String email;
  final DateTime? dateOfBirth;
  final double? heightCm;
  final double? weightKg;
  final String? experienceLevel;
  final String? trainingLocation;
  final bool isGuest;

  bool get onboardingComplete =>
      experienceLevel != null && trainingLocation != null;

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
        id: json['id'] as String,
        displayName: json['display_name'] as String? ?? '',
        email: json['email'] as String? ?? '',
        dateOfBirth: json['date_of_birth'] == null
            ? null
            : DateTime.tryParse(json['date_of_birth'] as String),
        heightCm: (json['height_cm'] as num?)?.toDouble(),
        weightKg: (json['weight_kg'] as num?)?.toDouble(),
        experienceLevel: json['experience_level'] as String?,
        trainingLocation: json['training_location'] as String?,
        isGuest: json['is_guest'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'display_name': displayName,
        'date_of_birth': dateOfBirth?.toIso8601String().split('T').first,
        'height_cm': heightCm,
        'weight_kg': weightKg,
        'experience_level': experienceLevel,
        'training_location': trainingLocation,
      };

  Profile copyWith({
    String? displayName,
    DateTime? dateOfBirth,
    double? heightCm,
    double? weightKg,
    String? experienceLevel,
    String? trainingLocation,
  }) =>
      Profile(
        id: id,
        displayName: displayName ?? this.displayName,
        email: email,
        dateOfBirth: dateOfBirth ?? this.dateOfBirth,
        heightCm: heightCm ?? this.heightCm,
        weightKg: weightKg ?? this.weightKg,
        experienceLevel: experienceLevel ?? this.experienceLevel,
        trainingLocation: trainingLocation ?? this.trainingLocation,
        isGuest: isGuest,
      );

  @override
  List<Object?> get props =>
      [id, displayName, email, experienceLevel, trainingLocation, heightCm, weightKg];
}

class UserGoal extends Equatable {
  const UserGoal({required this.goalType, this.isPrimary = false, this.targetText});

  final String goalType;
  final bool isPrimary;
  final String? targetText;

  static const knownGoals = [
    'muscle_building',
    'weight_management',
    'strength',
    'general_fitness',
    'endurance',
    'flexibility',
  ];

  factory UserGoal.fromJson(Map<String, dynamic> json) => UserGoal(
        goalType: json['goal_type'] as String,
        isPrimary: json['is_primary'] as bool? ?? false,
        targetText: json['target_text'] as String?,
      );

  @override
  List<Object?> get props => [goalType, isPrimary];
}

class NotificationPrefs extends Equatable {
  const NotificationPrefs({
    this.workoutReminders = true,
    this.streakReminders = true,
    this.achievements = true,
    this.newExercises = false,
    this.subscription = true,
    this.activity = true,
    this.quietHoursStart,
    this.quietHoursEnd,
  });

  final bool workoutReminders;
  final bool streakReminders;
  final bool achievements;
  final bool newExercises;
  final bool subscription;
  final bool activity;
  final String? quietHoursStart;
  final String? quietHoursEnd;

  factory NotificationPrefs.fromJson(Map<String, dynamic> json) => NotificationPrefs(
        workoutReminders: json['workout_reminders'] as bool? ?? true,
        streakReminders: json['streak_reminders'] as bool? ?? true,
        achievements: json['achievements'] as bool? ?? true,
        newExercises: json['new_exercises'] as bool? ?? false,
        subscription: json['subscription'] as bool? ?? true,
        activity: json['activity'] as bool? ?? true,
        quietHoursStart: json['quiet_hours_start'] as String?,
        quietHoursEnd: json['quiet_hours_end'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'workout_reminders': workoutReminders,
        'streak_reminders': streakReminders,
        'achievements': achievements,
        'new_exercises': newExercises,
        'subscription': subscription,
        'activity': activity,
        'quiet_hours_start': quietHoursStart,
        'quiet_hours_end': quietHoursEnd,
      };

  NotificationPrefs copyWith({
    bool? workoutReminders,
    bool? streakReminders,
    bool? achievements,
    bool? newExercises,
    bool? subscription,
    bool? activity,
    String? quietHoursStart,
    String? quietHoursEnd,
  }) =>
      NotificationPrefs(
        workoutReminders: workoutReminders ?? this.workoutReminders,
        streakReminders: streakReminders ?? this.streakReminders,
        achievements: achievements ?? this.achievements,
        newExercises: newExercises ?? this.newExercises,
        subscription: subscription ?? this.subscription,
        activity: activity ?? this.activity,
        quietHoursStart: quietHoursStart ?? this.quietHoursStart,
        quietHoursEnd: quietHoursEnd ?? this.quietHoursEnd,
      );

  @override
  List<Object?> get props =>
      [workoutReminders, streakReminders, achievements, newExercises, subscription, activity];
}

class Entitlement extends Equatable {
  const Entitlement({required this.entitlement, required this.active, this.validUntil});

  final String entitlement; // premium | coach
  final bool active;
  final DateTime? validUntil;

  bool get isExpired => validUntil != null && validUntil!.isBefore(DateTime.now());

  factory Entitlement.fromJson(Map<String, dynamic> json) => Entitlement(
        entitlement: json['entitlement'] as String,
        active: json['active'] as bool? ?? false,
        validUntil: json['valid_until'] == null
            ? null
            : DateTime.parse(json['valid_until'] as String),
      );

  @override
  List<Object?> get props => [entitlement, active, validUntil];
}

/// Server-verified subscription status (never a client-side flag).
class SubscriptionStatus extends Equatable {
  const SubscriptionStatus({
    required this.entitlements,
    required this.fetchedAt,
    this.store,
    this.expiresAt,
    this.willRenew,
  });

  final List<Entitlement> entitlements;
  final DateTime fetchedAt;
  final String? store;
  final DateTime? expiresAt;
  final bool? willRenew;

  /// Entitlement cache TTL — offline trust must be time-limited (§19).
  static const cacheTtl = Duration(hours: 24);

  bool get isStale => DateTime.now().difference(fetchedAt) > cacheTtl;
  bool get isPremium =>
      entitlements.any((e) => e.entitlement == 'premium' && e.active && !e.isExpired);

  factory SubscriptionStatus.fromJson(Map<String, dynamic> json) => SubscriptionStatus(
        entitlements: (json['entitlements'] as List<dynamic>? ?? const [])
            .map((e) => Entitlement.fromJson(e as Map<String, dynamic>))
            .toList(),
        fetchedAt: json['fetched_at'] == null
            ? DateTime.now()
            : DateTime.parse(json['fetched_at'] as String),
        store: json['store'] as String?,
        expiresAt: json['expires_at'] == null
            ? null
            : DateTime.parse(json['expires_at'] as String),
        willRenew: json['will_renew'] as bool?,
      );

  @override
  List<Object?> get props => [entitlements, fetchedAt];
}

class BodyMeasurement extends Equatable {
  const BodyMeasurement({
    required this.measuredOn,
    this.weightKg,
    this.chestCm,
    this.waistCm,
    this.hipsCm,
    this.armCm,
    this.thighCm,
  });

  final DateTime measuredOn;
  final double? weightKg;
  final double? chestCm;
  final double? waistCm;
  final double? hipsCm;
  final double? armCm;
  final double? thighCm;

  factory BodyMeasurement.fromJson(Map<String, dynamic> json) => BodyMeasurement(
        measuredOn: DateTime.parse(json['measured_on'] as String),
        weightKg: (json['weight_kg'] as num?)?.toDouble(),
        chestCm: (json['chest_cm'] as num?)?.toDouble(),
        waistCm: (json['waist_cm'] as num?)?.toDouble(),
        hipsCm: (json['hips_cm'] as num?)?.toDouble(),
        armCm: (json['arm_cm'] as num?)?.toDouble(),
        thighCm: (json['thigh_cm'] as num?)?.toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'measured_on': measuredOn.toIso8601String().split('T').first,
        'weight_kg': weightKg,
        'chest_cm': chestCm,
        'waist_cm': waistCm,
        'hips_cm': hipsCm,
        'arm_cm': armCm,
        'thigh_cm': thighCm,
      };

  @override
  List<Object?> get props => [measuredOn, weightKg, waistCm];
}

/// Dashboard aggregates returned by GET /v1/dashboard (edge function/RPC).
class DashboardSummary extends Equatable {
  const DashboardSummary({
    required this.totalWorkouts,
    required this.weeklyWorkouts,
    required this.currentStreak,
    required this.totalVolumeKg,
    required this.weeklyMinutes,
    required this.musclesTrainedThisWeek,
    required this.recentWorkouts,
    required this.personalRecords,
    required this.goalTypes,
    this.lastWorkoutAt,
  });

  final int totalWorkouts;
  final int weeklyWorkouts;
  final int currentStreak;
  final double totalVolumeKg;
  final int weeklyMinutes;
  final List<String> musclesTrainedThisWeek;
  final List<Map<String, dynamic>> recentWorkouts;
  final List<Map<String, dynamic>> personalRecords;
  final List<String> goalTypes;
  final DateTime? lastWorkoutAt;

  factory DashboardSummary.fromJson(Map<String, dynamic> json) => DashboardSummary(
        totalWorkouts: json['total_workouts'] as int? ?? 0,
        weeklyWorkouts: json['weekly_workouts'] as int? ?? 0,
        currentStreak: json['current_streak'] as int? ?? 0,
        totalVolumeKg: (json['total_volume_kg'] as num?)?.toDouble() ?? 0,
        weeklyMinutes: json['weekly_minutes'] as int? ?? 0,
        musclesTrainedThisWeek: (json['muscles_trained_this_week'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
        recentWorkouts: (json['recent_workouts'] as List<dynamic>? ?? const [])
            .map((e) => e as Map<String, dynamic>)
            .toList(),
        personalRecords: (json['personal_records'] as List<dynamic>? ?? const [])
            .map((e) => e as Map<String, dynamic>)
            .toList(),
        goalTypes: (json['goal_types'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
        lastWorkoutAt: json['last_workout_at'] == null
            ? null
            : DateTime.parse(json['last_workout_at'] as String),
      );

  @override
  List<Object?> get props => [totalWorkouts, weeklyWorkouts, currentStreak];
}
