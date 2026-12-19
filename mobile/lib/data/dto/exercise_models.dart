import 'package:equatable/equatable.dart';

/// Muscle involvement of an exercise (anatomically reviewed mapping).
class ExerciseMuscle extends Equatable {
  const ExerciseMuscle({
    required this.muscleId,
    required this.slug,
    required this.name,
    required this.role, // primary | secondary
    this.side = 'both',
  });

  final String muscleId;
  final String slug;
  final String name;
  final String role;
  final String side;

  factory ExerciseMuscle.fromJson(Map<String, dynamic> json) {
    final muscle = json['muscles'] as Map<String, dynamic>? ?? json;
    return ExerciseMuscle(
      muscleId: muscle['id'] as String,
      slug: muscle['slug'] as String? ?? '',
      name: muscle['name'] as String? ?? '',
      role: json['role'] as String? ?? 'secondary',
      side: json['side'] as String? ?? 'both',
    );
  }

  @override
  List<Object?> get props => [muscleId, role, side];
}

class ExerciseEquipment extends Equatable {
  const ExerciseEquipment({required this.id, required this.slug, required this.name, required this.category});

  final String id;
  final String slug;
  final String name;
  final String category;

  factory ExerciseEquipment.fromJson(Map<String, dynamic> json) {
    final eq = json['equipment'] as Map<String, dynamic>? ?? json;
    return ExerciseEquipment(
      id: eq['id'] as String,
      slug: eq['slug'] as String? ?? '',
      name: eq['name'] as String? ?? '',
      category: eq['category'] as String? ?? 'bodyweight',
    );
  }

  @override
  List<Object?> get props => [id];
}

class ExerciseStep extends Equatable {
  const ExerciseStep({required this.stepNumber, required this.instruction});

  final int stepNumber;
  final String instruction;

  factory ExerciseStep.fromJson(Map<String, dynamic> json) => ExerciseStep(
        stepNumber: json['step_number'] as int,
        instruction: json['instruction'] as String,
      );

  @override
  List<Object?> get props => [stepNumber, instruction];
}

class ExerciseTutorial extends Equatable {
  const ExerciseTutorial({
    required this.title,
    required this.startingPosition,
    required this.breathing,
    required this.commonMistakes,
    required this.safetyNotes,
    this.postureGuidance,
    this.beginnerModification,
  });

  final String title;
  final String startingPosition;
  final String breathing;
  final List<String> commonMistakes;
  final String safetyNotes;
  final String? postureGuidance;
  final String? beginnerModification;

  factory ExerciseTutorial.fromJson(Map<String, dynamic> json) => ExerciseTutorial(
        title: json['title'] as String? ?? '',
        startingPosition: json['starting_position'] as String? ?? '',
        breathing: json['breathing'] as String? ?? '',
        commonMistakes:
            (json['common_mistakes'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        safetyNotes: json['safety_notes'] as String? ?? '',
        postureGuidance: json['posture_guidance'] as String?,
        beginnerModification: json['beginner_modification'] as String?,
      );

  @override
  List<Object?> get props => [title, startingPosition, breathing];
}

class Exercise extends Equatable {
  const Exercise({
    required this.id,
    required this.slug,
    required this.name,
    required this.description,
    required this.difficulty,
    required this.category,
    required this.primaryMuscles,
    required this.secondaryMuscles,
    required this.equipment,
    required this.recommendedSets,
    required this.recommendedReps,
    required this.restSeconds,
    required this.isPremium,
    required this.contentVersion,
    this.popularityScore = 0,
    this.thumbnailUrl,
    this.videoUrl,
    this.animationAssetKey,
    this.tutorial,
    this.steps = const [],
  });

  final String id;
  final String slug;
  final String name;
  final String description;
  final String difficulty; // beginner | intermediate | advanced
  final String category;
  final List<ExerciseMuscle> primaryMuscles;
  final List<ExerciseMuscle> secondaryMuscles;
  final List<ExerciseEquipment> equipment;
  final int recommendedSets;
  final int recommendedReps;
  final int restSeconds;
  final bool isPremium;
  final String contentVersion;
  final double popularityScore;
  final String? thumbnailUrl;
  final String? videoUrl;
  final String? animationAssetKey;
  final ExerciseTutorial? tutorial;
  final List<ExerciseStep> steps;

  factory Exercise.fromJson(Map<String, dynamic> json) {
    final muscles = (json['exercise_muscles'] as List<dynamic>? ?? const [])
        .map((e) => ExerciseMuscle.fromJson(e as Map<String, dynamic>))
        .toList();
    final tutorials = json['exercise_tutorials'] as List<dynamic>?;
    final tutorialJson =
        (tutorials != null && tutorials.isNotEmpty) ? tutorials.first as Map<String, dynamic> : null;
    return Exercise(
      id: json['id'] as String,
      slug: json['slug'] as String,
      name: json['name'] as String,
      description: json['description'] as String? ?? '',
      difficulty: json['difficulty'] as String,
      category: json['category'] as String,
      primaryMuscles: muscles.where((m) => m.role == 'primary').toList(),
      secondaryMuscles: muscles.where((m) => m.role == 'secondary').toList(),
      equipment: (json['exercise_equipment'] as List<dynamic>? ?? const [])
          .map((e) => ExerciseEquipment.fromJson(e as Map<String, dynamic>))
          .toList(),
      recommendedSets: json['recommended_sets'] as int? ?? 3,
      recommendedReps: json['recommended_reps'] as int? ?? 10,
      restSeconds: json['rest_seconds'] as int? ?? 60,
      isPremium: json['is_premium'] as bool? ?? false,
      contentVersion: json['content_version'] as String? ?? '1.0.0',
      popularityScore: (json['popularity_score'] as num?)?.toDouble() ?? 0,
      thumbnailUrl: json['thumbnail_url'] as String?,
      videoUrl: json['video_url'] as String?,
      animationAssetKey: json['animation_asset_key'] as String?,
      tutorial: tutorialJson == null ? null : ExerciseTutorial.fromJson(tutorialJson),
      steps: tutorialJson == null
          ? const []
          : (tutorialJson['exercise_steps'] as List<dynamic>? ?? const [])
              .map((e) => ExerciseStep.fromJson(e as Map<String, dynamic>))
              .toList(growable: false),
    );
  }

  /// Adapter for the `muscle_exercises` RPC row shape (flat columns +
  /// a single `role` describing this muscle's involvement).
  factory Exercise.fromMuscleRpcRow(Map<String, dynamic> json) {
    return Exercise.fromJson({
      ...json,
      'id': json['exercise_id'] ?? json['id'],
      'exercise_muscles': <dynamic>[
        {
          'role': json['role'] ?? 'primary',
          'side': 'both',
          'muscles': {'id': '', 'slug': '', 'name': ''},
        },
      ],
      'exercise_equipment': const <dynamic>[],
      'exercise_tutorials': const <dynamic>[],
    });
  }

  /// True when this exercise primarily targets the viewed muscle.
  bool get targetsPrimary => primaryMuscles.isNotEmpty;

  Exercise copyWith({ExerciseTutorial? tutorial, List<ExerciseStep>? steps}) => Exercise(
        id: id,
        slug: slug,
        name: name,
        description: description,
        difficulty: difficulty,
        category: category,
        primaryMuscles: primaryMuscles,
        secondaryMuscles: secondaryMuscles,
        equipment: equipment,
        recommendedSets: recommendedSets,
        recommendedReps: recommendedReps,
        restSeconds: restSeconds,
        isPremium: isPremium,
        contentVersion: contentVersion,
        popularityScore: popularityScore,
        thumbnailUrl: thumbnailUrl,
        videoUrl: videoUrl,
        animationAssetKey: animationAssetKey,
        tutorial: tutorial ?? this.tutorial,
        steps: steps ?? this.steps,
      );

  @override
  List<Object?> get props =>
      [id, slug, name, difficulty, isPremium, contentVersion, popularityScore];
}

/// Query filters for the exercise library (mirrors GET /v1/exercises).
class ExerciseFilter extends Equatable {
  const ExerciseFilter({
    this.muscleSlugs = const [],
    this.equipmentSlugs = const [],
    this.difficulties = const [],
    this.categories = const [],
    this.search,
    this.sort = ExerciseSort.popularity,
    this.onlyAvailableEquipment = false,
    this.page = 0,
    this.pageSize = 20,
  });

  final List<String> muscleSlugs;
  final List<String> equipmentSlugs;
  final List<String> difficulties;
  final List<String> categories;
  final String? search;
  final ExerciseSort sort;
  final bool onlyAvailableEquipment;
  final int page;
  final int pageSize;

  ExerciseFilter copyWith({
    List<String>? muscleSlugs,
    List<String>? equipmentSlugs,
    List<String>? difficulties,
    List<String>? categories,
    String? search,
    ExerciseSort? sort,
    bool? onlyAvailableEquipment,
    int? page,
    int? pageSize,
  }) =>
      ExerciseFilter(
        muscleSlugs: muscleSlugs ?? this.muscleSlugs,
        equipmentSlugs: equipmentSlugs ?? this.equipmentSlugs,
        difficulties: difficulties ?? this.difficulties,
        categories: categories ?? this.categories,
        search: search,
        sort: sort ?? this.sort,
        onlyAvailableEquipment: onlyAvailableEquipment ?? this.onlyAvailableEquipment,
        page: page ?? this.page,
        pageSize: pageSize ?? this.pageSize,
      );

  @override
  List<Object?> get props =>
      [muscleSlugs, equipmentSlugs, difficulties, categories, search, sort, onlyAvailableEquipment, page];
}

enum ExerciseSort { popularity, nameAsc, nameDesc, difficulty }
