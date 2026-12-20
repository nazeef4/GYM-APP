import 'package:equatable/equatable.dart';

/// Body region → muscle group → muscle hierarchy (public read content).
class BodyRegion extends Equatable {
  const BodyRegion({required this.id, required this.slug, required this.name});

  final String id;
  final String slug;
  final String name;

  factory BodyRegion.fromJson(Map<String, dynamic> json) => BodyRegion(
        id: json['id'] as String,
        slug: json['slug'] as String,
        name: json['name'] as String,
      );

  @override
  List<Object?> get props => [id, slug, name];
}

class MuscleGroup extends Equatable {
  const MuscleGroup({
    required this.id,
    required this.slug,
    required this.name,
    required this.regionSlug,
    this.description,
  });

  final String id;
  final String slug;
  final String name;
  final String regionSlug;
  final String? description;

  factory MuscleGroup.fromJson(Map<String, dynamic> json) => MuscleGroup(
        id: json['id'] as String,
        slug: json['slug'] as String,
        name: json['name'] as String,
        regionSlug: (json['body_regions'] as Map<String, dynamic>?)?['slug'] as String? ?? '',
        description: json['description'] as String?,
      );

  @override
  List<Object?> get props => [id, slug, name];
}

class Muscle extends Equatable {
  const Muscle({
    required this.id,
    required this.slug,
    required this.name,
    required this.side,
    required this.description,
    required this.groupSlug,
    required this.groupName,
    this.functionText,
  });

  final String id;
  final String slug;
  final String name;
  final String side; // both | left | right
  final String description;
  final String groupSlug;
  final String groupName;
  final String? functionText;

  factory Muscle.fromJson(Map<String, dynamic> json) {
    final group = json['muscle_groups'] as Map<String, dynamic>?;
    return Muscle(
      id: json['id'] as String,
      slug: json['slug'] as String,
      name: json['name'] as String,
      side: json['side'] as String? ?? 'both',
      description: json['description'] as String? ?? '',
      groupSlug: group?['slug'] as String? ?? '',
      groupName: group?['name'] as String? ?? '',
      functionText: json['function_text'] as String?,
    );
  }

  @override
  List<Object?> get props => [id, slug, name, side];
}

/// Mesh manifest consumed by the 3D engine during `init`.
class MuscleMeshMapping extends Equatable {
  const MuscleMeshMapping({required this.muscleId, required this.meshNames});

  final String muscleId;
  final List<String> meshNames;

  factory MuscleMeshMapping.fromJson(Map<String, dynamic> json) => MuscleMeshMapping(
        muscleId: json['muscle_id'] as String,
        meshNames: [json['mesh_name'] as String],
      );

  Map<String, dynamic> toJson() => {'muscleId': muscleId, 'meshNames': meshNames};

  @override
  List<Object?> get props => [muscleId, meshNames];
}
