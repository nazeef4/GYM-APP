import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors.dart';
import '../dto/anatomy_models.dart';
import '../dto/exercise_models.dart';
import '../supabase/supabase_service.dart';

/// Read-side repository for anatomy + exercise library content (public,
/// RLS-scoped reads of published content).
class ContentRepository {
  ContentRepository({SupabaseClient? db}) : _db = db ?? SupabaseService.client;

  final SupabaseClient _db;

  /// All muscles grouped for the explorer + search, incl. 3D mesh mappings.
  Future<AnatomyCatalog> fetchAnatomyCatalog() async {
    try {
      final musclesFuture = _db
          .from('muscles')
          .select('*, muscle_groups(slug, name, body_regions(slug, name))')
          .order('sort_order');
      final groupsFuture =
          _db.from('muscle_groups').select('*, body_regions(slug, name)').order('sort_order');
      final meshesFuture =
          _db.from('muscle_mesh_mappings').select('muscle_id, mesh_name').eq('asset_key', 'anatomy_v1');
      final results = await Future.wait([musclesFuture, groupsFuture, meshesFuture]);

      final muscleRows = results[0] as List<dynamic>;
      final groupRows = results[1] as List<dynamic>;
      final meshRows = results[2] as List<dynamic>;

      final muscles = muscleRows
          .map((r) => Muscle.fromJson(r as Map<String, dynamic>))
          .toList(growable: false);
      final groups = groupRows
          .map((r) => MuscleGroup.fromJson(r as Map<String, dynamic>))
          .toList(growable: false);

      // group meshes by muscle for the JS manifest
      final byMuscle = <String, List<String>>{};
      for (final row in meshRows.cast<Map<String, dynamic>>()) {
        final id = row['muscle_id'] as String;
        (byMuscle[id] ??= []).add(row['mesh_name'] as String);
      }
      final mappings = byMuscle.entries
          .map((e) => MuscleMeshMapping(muscleId: e.key, meshNames: e.value))
          .toList(growable: false);

      return AnatomyCatalog(muscles: muscles, groups: groups, meshMappings: mappings);
    } catch (e) {
      throw mapException(e, context: 'loading anatomy');
    }
  }

  /// Exercises for a muscle via the versioned RPC (primary ordered first).
  Future<List<Exercise>> fetchMuscleExercises(String muscleId) async {
    try {
      final rows = await _db.rpc<dynamic>('muscle_exercises', params: {'p_muscle_id': muscleId});
      return (rows as List<dynamic>)
          .map((r) => Exercise.fromMuscleRpcRow(r as Map<String, dynamic>))
          .toList(growable: false);
    } catch (e) {
      throw mapException(e, context: 'loading muscle exercises');
    }
  }

  /// Filtered + paginated exercise library.
  ///
  /// Muscle/equipment filters are resolved to exercise ids in a pre-query
  /// (correct for many-to-many joins — embedded-resource filters in PostgREST
  /// filter child rows, not parents, unless `!inner` is used).
  Future<ExercisePage> fetchExercises(ExerciseFilter filter) async {
    try {
      var idQuery = _db.from('exercises').select('id');

      if (filter.muscleSlugs.isNotEmpty) {
        final muscleRows = await _db
            .from('exercise_muscles')
            .select('exercise_id, muscles!inner(slug)')
            .filter('muscles.slug', 'in', '(${filter.muscleSlugs.join(',')})');
        final ids = (muscleRows as List<dynamic>)
            .map((r) => (r as Map<String, dynamic>)['exercise_id'] as String)
            .toSet()
            .toList();
        if (ids.isEmpty) return ExercisePage(
            exercises: const [], page: filter.page, pageSize: filter.pageSize, hasMore: false);
        idQuery = idQuery.inFilter('id', ids);
      }

      if (filter.equipmentSlugs.isNotEmpty) {
        final eqRows = await _db
            .from('exercise_equipment')
            .select('exercise_id, equipment!inner(slug)')
            .filter('equipment.slug', 'in', '(${filter.equipmentSlugs.join(',')})');
        final ids = (eqRows as List<dynamic>)
            .map((r) => (r as Map<String, dynamic>)['exercise_id'] as String)
            .toSet()
            .toList();
        if (ids.isEmpty) return ExercisePage(
            exercises: const [], page: filter.page, pageSize: filter.pageSize, hasMore: false);
        idQuery = idQuery.inFilter('id', ids);
      }

      final matchedIds = (await idQuery as List<dynamic>)
          .map((r) => (r as Map<String, dynamic>)['id'] as String)
          .toList();

      var query = _db.from('exercises').select('''
            *,
            exercise_muscles(role, side, muscles(id, slug, name)),
            exercise_equipment(equipment(id, slug, name, category))
          ''');

      if (matchedIds.isNotEmpty) {
        query = query.inFilter('id', matchedIds);
      } else if (filter.muscleSlugs.isNotEmpty || filter.equipmentSlugs.isNotEmpty) {
        return ExercisePage(
            exercises: const [], page: filter.page, pageSize: filter.pageSize, hasMore: false);
      }

      if (filter.search != null && filter.search!.trim().isNotEmpty) {
        final term = filter.search!.trim().replaceAll(',', ' ');
        query = query.or('name.ilike.%$term%,description.ilike.%$term%');
      }
      if (filter.difficulties.isNotEmpty) {
        query = query.inFilter('difficulty', filter.difficulties);
      }
      if (filter.categories.isNotEmpty) {
        query = query.inFilter('category', filter.categories);
      }

      final ordered = switch (filter.sort) {
        ExerciseSort.popularity => query.order('popularity_score', ascending: false),
        ExerciseSort.nameAsc => query.order('name', ascending: true),
        ExerciseSort.nameDesc => query.order('name', ascending: false),
        ExerciseSort.difficulty => query.order('difficulty', ascending: true),
      };

      final from = filter.page * filter.pageSize;
      final rows = await ordered.range(from, from + filter.pageSize - 1);

      final exercises = (rows as List<dynamic>)
          .map((r) => Exercise.fromJson(r as Map<String, dynamic>))
          .toList(growable: false);

      return ExercisePage(
        exercises: exercises,
        page: filter.page,
        pageSize: filter.pageSize,
        hasMore: exercises.length == filter.pageSize,
      );
    } catch (e) {
      throw mapException(e, context: 'loading exercises');
    }
  }

  /// Full detail incl. approved tutorial + steps.
  Future<Exercise> fetchExerciseDetail(String slug) async {
    try {
      final rows = await _db
          .from('exercises')
          .select('''
            *,
            exercise_muscles(role, side, muscles(id, slug, name)),
            exercise_equipment(equipment(id, slug, name, category)),
            exercise_tutorials(*, exercise_steps(*))
          ''')
          .eq('slug', slug)
          .eq('status', 'published')
          .limit(1);
      if (rows.isEmpty) throw const NotFoundException('Exercise not found.');
      final json = (rows as List).first as Map<String, dynamic>;
      return Exercise.fromJson(json);
    } catch (e) {
      throw mapException(e, context: 'loading exercise');
    }
  }

  /// Equipment list for filters.
  Future<List<Map<String, dynamic>>> fetchEquipment() async {
    try {
      final rows = await _db.from('equipment').select('slug, name, category').order('sort_order');
      return (rows as List<dynamic>).cast<Map<String, dynamic>>();
    } catch (e) {
      throw mapException(e, context: 'loading equipment');
    }
  }
}

class AnatomyCatalog {
  const AnatomyCatalog({
    required this.muscles,
    required this.groups,
    required this.meshMappings,
  });

  final List<Muscle> muscles;
  final List<MuscleGroup> groups;
  final List<MuscleMeshMapping> meshMappings;

  /// Payload for the WebView `init` command.
  Map<String, dynamic> manifestJson() => {
        'assetKey': 'anatomy_v1',
        'muscles': meshMappings.map((m) => m.toJson()).toList(),
      };
}

class ExercisePage {
  const ExercisePage({
    required this.exercises,
    required this.page,
    required this.pageSize,
    required this.hasMore,
  });

  final List<Exercise> exercises;
  final int page;
  final int pageSize;
  final bool hasMore;
}

final contentRepositoryProvider = Provider<ContentRepository>((ref) => ContentRepository());

/// Catalog for the anatomy explorer (cached across screens).
final anatomyCatalogProvider = FutureProvider<AnatomyCatalog>((ref) async {
  return ref.watch(contentRepositoryProvider).fetchAnatomyCatalog();
});

/// Paginated library driven by an [ExerciseFilter] notifier.
final exerciseFilterProvider =
    NotifierProvider<ExerciseFilterNotifier, ExerciseFilter>(ExerciseFilterNotifier.new);

class ExerciseFilterNotifier extends Notifier<ExerciseFilter> {
  @override
  ExerciseFilter build() => const ExerciseFilter();

  void setSearch(String? value) =>
      state = state.copyWith(search: value, page: 0);
  void toggleMuscle(String slug) {
    final next = List<String>.from(state.muscleSlugs);
    next.contains(slug) ? next.remove(slug) : next.add(slug);
    state = state.copyWith(muscleSlugs: next, page: 0);
  }

  void toggleEquipment(String slug) {
    final next = List<String>.from(state.equipmentSlugs);
    next.contains(slug) ? next.remove(slug) : next.add(slug);
    state = state.copyWith(equipmentSlugs: next, page: 0);
  }

  void toggleDifficulty(String value) {
    final next = List<String>.from(state.difficulties);
    next.contains(value) ? next.remove(value) : next.add(value);
    state = state.copyWith(difficulties: next, page: 0);
  }

  void setSort(ExerciseSort sort) => state = state.copyWith(sort: sort, page: 0);
  void setOnlyAvailable(bool value) =>
      state = state.copyWith(onlyAvailableEquipment: value, page: 0);
  void clear() => state = const ExerciseFilter();
  void nextPage() => state = state.copyWith(page: state.page + 1);
}

final exercisesProvider = FutureProvider<ExercisePage>((ref) {
  final filter = ref.watch(exerciseFilterProvider);
  return ref.watch(contentRepositoryProvider).fetchExercises(filter);
});
