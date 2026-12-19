import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics.dart';
import '../../core/errors.dart';
import '../../data/dto/anatomy_models.dart';
import '../../data/dto/exercise_models.dart';
import '../../data/repositories/content_repository.dart';
import 'anatomy_bridge.dart';

/// State of the anatomy explorer: catalog, selection, and the loaded
/// exercise list for the active muscle.
class AnatomyState {
  const AnatomyState({
    this.selectedMuscleIds = const {},
    this.activeMuscle,
    this.muscleExercises = const [],
    this.exercisesLoading = false,
    this.multiSelect = false,
    this.webgl2 = true,
    this.fallbackMode = false,
    this.view = 'front',
    this.error,
  });

  final Set<String> selectedMuscleIds;
  final Muscle? activeMuscle;
  final List<Exercise> muscleExercises;
  final bool exercisesLoading;
  final bool multiSelect;
  final bool webgl2;
  final bool fallbackMode;
  final String view;
  final String? error;

  AnatomyState copyWith({
    Set<String>? selectedMuscleIds,
    Muscle? activeMuscle,
    bool clearActiveMuscle = false,
    List<Exercise>? muscleExercises,
    bool? exercisesLoading,
    bool? multiSelect,
    bool? webgl2,
    bool? fallbackMode,
    String? view,
    String? error,
    bool clearError = false,
  }) =>
      AnatomyState(
        selectedMuscleIds: selectedMuscleIds ?? this.selectedMuscleIds,
        activeMuscle: clearActiveMuscle ? null : activeMuscle ?? this.activeMuscle,
        muscleExercises: muscleExercises ?? this.muscleExercises,
        exercisesLoading: exercisesLoading ?? this.exercisesLoading,
        multiSelect: multiSelect ?? this.multiSelect,
        webgl2: webgl2 ?? this.webgl2,
        fallbackMode: fallbackMode ?? this.fallbackMode,
        view: view ?? this.view,
        error: clearError ? null : error ?? this.error,
      );
}

class AnatomyController extends Notifier<AnatomyState> {
  AnatomyBridge? bridge;

  @override
  AnatomyState build() => const AnatomyState();

  // ---------------------------------------------------------- bridge wiring --
  void attachBridge(AnatomyBridge b) {
    bridge = b;
    _initScene();
  }

  Future<void> _initScene() async {
    final catalogAsync = ref.read(anatomyCatalogProvider);
    AnatomyCatalog catalog;
    try {
      catalog = await catalogAsync.future;
    } on AppException catch (e) {
      state = state.copyWith(error: e.message);
      return;
    }
    bridge?.send({
      'type': 'init',
      'manifest': catalog.manifestJson(),
      if (state.fallbackMode) 'quality': 'low',
    });
    Analytics.capture('anatomy_viewed');
  }

  // ------------------------------------------------------------ bridge events --
  void handleEvent(BridgeEvent event) {
    switch (event) {
      case BridgeReadyEvent(:final webgl2):
        state = state.copyWith(webgl2: webgl2);
        if (!webgl2) state = state.copyWith(fallbackMode: true);
      case FallbackEvent():
        state = state.copyWith(fallbackMode: true);
      case MuscleSelectedEvent(:final muscleId, :final multi):
        _onMuscleSelected(muscleId, multi: multi);
      case MuscleDeselectedEvent(:final muscleId):
        final next = Set<String>.from(state.selectedMuscleIds)..remove(muscleId);
        state = state.copyWith(selectedMuscleIds: next);
      case SelectionClearedEvent():
        state = state.copyWith(
          selectedMuscleIds: const {},
          clearActiveMuscle: true,
          muscleExercises: const [],
        );
      case CameraChangedEvent(:final view):
        state = state.copyWith(view: view);
      case BridgeErrorEvent(:final message, :final code):
        if (code == 'webgl_unavailable') {
          state = state.copyWith(fallbackMode: true);
        } else {
          state = state.copyWith(error: message);
        }
      case ModelLoadedEvent():
      case AnimationStateEvent():
        break; // consumed by tutorial screen state
    }
  }

  Future<void> _onMuscleSelected(String muscleId, {required bool multi}) async {
    final catalog = await _catalogOrNull();
    if (catalog == null) return;
    final muscle = catalog.muscles.cast<Muscle?>().firstWhere(
          (m) => m!.id == muscleId,
          orElse: () => null,
        );
    if (muscle == null) return;

    final next = multi
        ? (Set<String>.from(state.selectedMuscleIds)..add(muscleId))
        : {muscleId};

    state = state.copyWith(
      selectedMuscleIds: next,
      activeMuscle: muscle,
      exercisesLoading: true,
      muscleExercises: const [],
      clearError: true,
    );
    Analytics.capture('muscle_selected', properties: {'muscle': muscle.slug});

    try {
      final exercises =
          await ref.read(contentRepositoryProvider).fetchMuscleExercises(muscleId);
      state = state.copyWith(muscleExercises: exercises, exercisesLoading: false);
    } on AppException catch (e) {
      state = state.copyWith(error: e.message, exercisesLoading: false);
    }
  }

  Future<AnatomyCatalog?> _catalogOrNull() async {
    try {
      return await ref.read(anatomyCatalogProvider).future;
    } catch (_) {
      return null;
    }
  }

  // -------------------------------------------------------- user commands ----
  void selectMuscle(String muscleId, {bool additive = false}) {
    bridge?.send({
      'type': 'selectMuscle',
      'muscleId': muscleId,
      if (additive) 'additive': true,
    });
    // Scene echoes back through muscleSelected; if WebView is in fallback
    // mode the sheet is driven directly:
    if (state.fallbackMode) _onMuscleSelected(muscleId, multi: additive);
  }

  void clearSelection() => bridge?.send({'type': 'clearSelection'});

  void setMultiSelect(bool enabled) {
    state = state.copyWith(multiSelect: enabled);
    bridge?.send({'type': 'setMultiSelect', 'enabled': enabled});
  }

  void setView(String view) {
    state = state.copyWith(view: view);
    bridge?.send({'type': 'setView', 'view': view});
  }

  void resetCamera() => bridge?.send({'type': 'resetCamera'});

  void closeSheet() {
    state = state.copyWith(
      clearActiveMuscle: true,
      muscleExercises: const [],
      clearError: true,
    );
    bridge?.send({'type': 'clearSelection'});
  }

  Muscle? muscleById(String id) {
    final catalog = ref.read(anatomyCatalogProvider).valueOrNull;
    return catalog?.muscles.where((m) => m.id == id).firstOrNull;
  }

  /// Search muscles by name for the explorer search bar.
  Future<List<Muscle>> searchMuscles(String query) async {
    final catalog = await _catalogOrNull();
    if (catalog == null) return const [];
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return catalog.muscles
        .where((m) => m.name.toLowerCase().contains(q) || m.slug.contains(q))
        .take(8)
        .toList();
  }
}

final anatomyControllerProvider =
    NotifierProvider<AnatomyController, AnatomyState>(AnatomyController.new);

/// All muscles flattened for the fallback atlas list.
final allMusclesProvider = Provider<List<Muscle>>((ref) {
  final catalog = ref.watch(anatomyCatalogProvider).valueOrNull;
  return catalog?.muscles ?? const [];
});
