import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';


import '../../app/theme/app_theme.dart';
import '../../core/errors.dart';
import '../../data/dto/exercise_models.dart';
import '../../data/repositories/content_repository.dart';
import '../anatomy/anatomy_controller.dart';
import '../../design/states.dart';
import '../../design/widgets.dart';

/// Searchable, filterable exercise library (Workflow D entry point).
class ExerciseLibraryScreen extends ConsumerStatefulWidget {
  const ExerciseLibraryScreen({super.key});

  @override
  ConsumerState<ExerciseLibraryScreen> createState() => _ExerciseLibraryScreenState();
}

class _ExerciseLibraryScreenState extends ConsumerState<ExerciseLibraryScreen> {
  final _search = TextEditingController();
  bool _showFilters = false;

  /// When opened with ?picker=1 the screen pops the selected exercise back
  /// to the caller (plan editor) instead of pushing the detail route.
  bool get _pickerMode =>
      GoRouterState.of(context).uri.queryParameters['picker'] == '1';

  void _openExercise(Exercise exercise) {
    if (_pickerMode) {
      context.pop(exercise);
    } else {
      context.push('/library/exercise/${exercise.slug}');
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(exerciseFilterProvider);
    final exercises = ref.watch(exercisesProvider);
    final equipment = ref.watch(equipmentListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Exercise library'),
        actions: [
          IconButton(
            tooltip: 'Filters',
            icon: Badge(
              isLabelVisible: filter.muscleSlugs.isNotEmpty ||
                  filter.equipmentSlugs.isNotEmpty ||
                  filter.difficulties.isNotEmpty,
              label: Text(
                '${filter.muscleSlugs.length + filter.equipmentSlugs.length + filter.difficulties.length}',
              ),
              child: const Icon(Icons.tune),
            ),
            onPressed: () => setState(() => _showFilters = !_showFilters),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.sm),
            child: TextField(
              controller: _search,
              onChanged: (v) =>
                  ref.read(exerciseFilterProvider.notifier).setSearch(v),
              decoration: InputDecoration(
                hintText: 'Search exercises…',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _search.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _search.clear();
                          ref.read(exerciseFilterProvider.notifier).setSearch(null);
                        },
                      )
                    : null,
              ),
            ),
          ),
          if (_showFilters)
            _FilterPanel(equipment: equipment.valueOrNull ?? const [], filter: filter),
          Expanded(
            child: exercises.when(
              loading: () => const SkeletonList(),
              error: (e, _) => ErrorState(
                message: e is AppException ? e.message : '$e',
                onRetry: () => ref.invalidate(exercisesProvider),
              ),
              data: (page) {
                if (page.exercises.isEmpty) {
                  return EmptyState(
                    icon: Icons.search_off,
                    title: 'No exercises match',
                    message: 'Try clearing some filters.',
                    actionLabel: 'Clear filters',
                    onAction: () {
                      _search.clear();
                      ref.read(exerciseFilterProvider.notifier).clear();
                    },
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.xl),
                  itemCount: page.exercises.length + (page.hasMore ? 1 : 0),
                  itemBuilder: (context, i) {
                    if (i >= page.exercises.length) {
                      return Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Center(
                          child: TextButton(
                            onPressed: () =>
                                ref.read(exerciseFilterProvider.notifier).nextPage(),
                            child: const Text('Load more'),
                          ),
                        ),
                      );
                    }
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: ExerciseCard(
                        exercise: page.exercises[i],
                        onTap: _openExercise,
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterPanel extends ConsumerWidget {
  const _FilterPanel({required this.equipment, required this.filter});

  final List<Map<String, dynamic>> equipment;
  final ExerciseFilter filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(exerciseFilterProvider.notifier);
    final muscles = ref.watch(allMusclesProvider);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.vertical,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Muscle', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final m in muscles.take(26))
                  AppChip(
                    label: m.name,
                    selected: filter.muscleSlugs.contains(m.slug),
                    onTap: () => notifier.toggleMuscle(m.slug),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Equipment', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final eq in equipment)
                  AppChip(
                    label: eq['name'] as String,
                    selected: filter.equipmentSlugs.contains(eq['slug']),
                    onTap: () => notifier.toggleEquipment(eq['slug'] as String),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Difficulty', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                for (final d in const ['beginner', 'intermediate', 'advanced'])
                  AppChip(
                    label: d,
                    selected: filter.difficulties.contains(d),
                    onTap: () => notifier.toggleDifficulty(d),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: Text('Sort', style: Theme.of(context).textTheme.labelLarge),
                ),
                DropdownButton<ExerciseSort>(
                  value: filter.sort,
                  underline: const SizedBox.shrink(),
                  dropdownColor: AppColors.surfaceAlt,
                  items: const [
                    DropdownMenuItem(
                        value: ExerciseSort.popularity, child: Text('Popularity')),
                    DropdownMenuItem(value: ExerciseSort.nameAsc, child: Text('Name A–Z')),
                    DropdownMenuItem(value: ExerciseSort.nameDesc, child: Text('Name Z–A')),
                    DropdownMenuItem(value: ExerciseSort.difficulty, child: Text('Difficulty')),
                  ],
                  onChanged: (v) {
                    if (v != null) notifier.setSort(v);
                  },
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text('Only exercises for my equipment', style: TextStyle(fontSize: 13)),
                    value: filter.onlyAvailableEquipment,
                    onChanged: notifier.setOnlyAvailable,
                  ),
                ),
                TextButton(
                  onPressed: () {
                    _clearSearch(ref);
                    notifier.clear();
                  },
                  child: const Text('Reset'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _clearSearch(WidgetRef ref) {
    // search text lives in the parent TextField; clear the filter value here
    ref.read(exerciseFilterProvider.notifier).setSearch(null);
  }
}

/// Reusable exercise card (library, favorites, recommendations).
class ExerciseCard extends ConsumerWidget {
  const ExerciseCard({super.key, required this.exercise, this.onTap});

  final Exercise exercise;
  final void Function(Exercise exercise)? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final primary = exercise.primaryMuscles.isNotEmpty
        ? exercise.primaryMuscles.first.name
        : exercise.secondaryMuscles.isNotEmpty
            ? exercise.secondaryMuscles.first.name
            : '';

    return AppCard(
      onTap: onTap != null
          ? () => onTap!(exercise)
          : () => context.push('/library/exercise/${exercise.slug}'),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.surfaceAlt,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            clipBehavior: Clip.antiAlias,
            child: exercise.thumbnailUrl == null
                ? const Icon(Icons.fitness_center, color: AppColors.textMuted)
                : Image.network(
                    exercise.thumbnailUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        const Icon(Icons.fitness_center, color: AppColors.textMuted),
                  ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(exercise.name,
                          style: text.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    if (exercise.isPremium)
                      const AppBadge(label: 'PRO', color: AppColors.warning),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    if (primary.isNotEmpty) primary,
                    exercise.difficulty,
                  ].join(' · '),
                  style: text.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.textMuted),
        ],
      ),
    );
  }
}

/// Equipment catalog for the filter panel.
final equipmentListProvider = FutureProvider<List<Map<String, dynamic>>>(
    (ref) => ref.watch(contentRepositoryProvider).fetchEquipment());
