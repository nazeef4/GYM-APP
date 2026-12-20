import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../core/analytics.dart';
import '../../core/errors.dart';
import '../../data/dto/exercise_models.dart';
import '../../data/dto/workout_models.dart';
import '../../data/repositories/content_repository.dart';
import '../../data/repositories/profile_repository.dart';
import '../../data/repositories/subscription_repository.dart';
import '../../data/repositories/workout_repository.dart';
import '../../design/states.dart';
import '../../design/widgets.dart';

/// Full exercise detail: description, muscles, equipment, tutorial content,
/// favorite toggle, premium gate and CTAs (add to workout / watch 3D).
class ExerciseDetailScreen extends ConsumerStatefulWidget {
  const ExerciseDetailScreen({super.key, required this.slug});

  final String slug;

  @override
  ConsumerState<ExerciseDetailScreen> createState() => _ExerciseDetailScreenState();
}

class _ExerciseDetailScreenState extends ConsumerState<ExerciseDetailScreen> {
  @override
  void initState() {
    super.initState();
    Analytics.capture('exercise_viewed', properties: {'exercise': widget.slug});
    Future(() => ref.read(profileRepositoryProvider).markExerciseViewed(widget.slug));
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(exerciseDetailProvider(widget.slug));
    final favorites = ref.watch(favoritesProvider).valueOrNull ?? const <String>{};

    return detail.when(
      loading: () => const Scaffold(body: SkeletonList()),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: ErrorState(
          message: e is AppException ? e.message : '$e',
          onRetry: () => ref.invalidate(exerciseDetailProvider(widget.slug)),
        ),
      ),
      data: (exercise) {
        final isFav = favorites.contains(exercise.id);
        return Scaffold(
          appBar: AppBar(
            title: Text(exercise.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            actions: [
              IconButton(
                tooltip: isFav ? 'Remove favorite' : 'Add favorite',
                onPressed: () async {
                  final uid = ref.read(profileRepositoryProvider);
                  try {
                    await uid.toggleFavorite(exercise.id);
                    ref.invalidate(favoritesProvider);
                  } on AuthException {
                    if (context.mounted) {
                      context.push('/login?next=/library/exercise/${exercise.slug}');
                    }
                  }
                },
                icon: Icon(isFav ? Icons.favorite : Icons.favorite_border,
                    color: isFav ? AppColors.muscleActive : null),
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AppBadge(
                      label: exercise.difficulty,
                      color: switch (exercise.difficulty) {
                        'beginner' => AppColors.accent,
                        'intermediate' => AppColors.warning,
                        _ => AppColors.danger,
                      },
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    AppBadge(
                      label: exercise.category,
                      color: AppColors.primary,
                    ),
                    if (exercise.isPremium) ...[
                      const SizedBox(width: AppSpacing.sm),
                      const AppBadge(label: 'PREMIUM', color: AppColors.warning),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(exercise.description, style: Theme.of(context).textTheme.bodyLarge),
                const SizedBox(height: AppSpacing.xl),

                // ---- prescription ------------------------------------------
                AppCard(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _Stat(label: 'Sets', value: '${exercise.recommendedSets}'),
                      _Stat(label: 'Reps', value: '${exercise.recommendedReps}'),
                      _Stat(label: 'Rest', value: '${exercise.restSeconds}s'),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),

                // ---- muscles -----------------------------------------------
                if (exercise.primaryMuscles.isNotEmpty) ...[
                  Text('Primary muscles', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final m in exercise.primaryMuscles)
                        AppChip(
                          label: m.name,
                          selected: true,
                          onTap: () => context.go('/anatomy'),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
                if (exercise.secondaryMuscles.isNotEmpty) ...[
                  Text('Secondary muscles', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final m in exercise.secondaryMuscles)
                        AppChip(label: m.name, onTap: () => context.go('/anatomy')),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],

                // ---- equipment ---------------------------------------------
                if (exercise.equipment.isNotEmpty) ...[
                  Text('Equipment', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    children: [
                      for (final eq in exercise.equipment) AppChip(label: eq.name),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),
                ],

                // ---- tutorial content --------------------------------------
                if (exercise.tutorial != null) ...[
                  _TutorialContent(tutorial: exercise.tutorial!, steps: exercise.steps),
                  const SizedBox(height: AppSpacing.xl),
                ],

                // ---- alternatives (same primary muscle, different exercise) --
                _Alternatives(exercise: exercise),
                const SizedBox(height: AppSpacing.xxl),
              ],
            ),
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: '3D tutorial',
                      icon: Icons.play_circle_outline,
                      onPressed: () => _openTutorial(exercise),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: AppButton(
                      label: 'Add to workout',
                      variant: AppButtonVariant.secondary,
                      icon: Icons.add,
                      onPressed: () => _addToWorkout(exercise),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _openTutorial(Exercise exercise) {
    if (exercise.isPremium && !ref.read(isPremiumProvider)) {
      context.push('/paywall?reason=tutorial');
      return;
    }
    context.push('/tutorial/${exercise.slug}');
  }

  void _addToWorkout(Exercise exercise) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (sheetContext) => _AddToWorkoutSheet(exercise: exercise),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        Text(value, style: text.headlineSmall?.copyWith(fontFamily: AppFonts.display)),
        Text(label, style: text.bodySmall),
      ],
    );
  }
}

class _TutorialContent extends StatelessWidget {
  const _TutorialContent({required this.tutorial, required this.steps});

  final ExerciseTutorial tutorial;
  final List<ExerciseStep> steps;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tutorial.title, style: text.titleLarge),
        const SizedBox(height: AppSpacing.md),
        _InfoRow(icon: Icons.flag_outlined, title: 'Starting position', body: tutorial.startingPosition),
        _InfoRow(icon: Icons.air, title: 'Breathing', body: tutorial.breathing),
        if (tutorial.postureGuidance != null)
          _InfoRow(icon: Icons.accessibility_new, title: 'Posture', body: tutorial.postureGuidance!),
        if (steps.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Text('Steps', style: text.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          for (final step in steps)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 11,
                    backgroundColor: AppColors.primary.withValues(alpha: 0.2),
                    child: Text('${step.stepNumber}',
                        style: const TextStyle(fontSize: 12, color: AppColors.primary)),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: Text(step.instruction, style: text.bodyMedium)),
                ],
              ),
            ),
        ],
        if (tutorial.commonMistakes.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Text('Common mistakes', style: text.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          for (final mistake in tutorial.commonMistakes)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.close, size: 16, color: AppColors.danger),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: Text(mistake, style: text.bodyMedium)),
                ],
              ),
            ),
        ],
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.warning.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.shield_outlined, size: 18, color: AppColors.warning),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  tutorial.safetyNotes.isEmpty
                      ? 'Warm up before training. Stop if you feel sharp pain. '
                          'This is general fitness guidance, not medical advice.'
                      : tutorial.safetyNotes,
                  style: text.bodySmall,
                ),
              ),
            ],
          ),
        ),
        if (tutorial.beginnerModification != null) ...[
          const SizedBox(height: AppSpacing.md),
          _InfoRow(
            icon: Icons.trending_down,
            title: 'Beginner modification',
            body: tutorial.beginnerModification!,
          ),
        ],
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.labelLarge),
                Text(body, style: text.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Alternatives extends ConsumerWidget {
  const _Alternatives({required this.exercise});

  final Exercise exercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primarySlugs = exercise.primaryMuscles.map((m) => m.slug).toSet();
    final filter = ExerciseFilter(muscleSlugs: primarySlugs.toList(), pageSize: 8);
    final alternatives = ref.watch(exerciseAlternativesProvider(filter));

    return alternatives.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (page) {
        final others = page.exercises.where((e) => e.id != exercise.id).toList();
        if (others.isEmpty) return const SizedBox.shrink();
        final text = Theme.of(context).textTheme;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Alternatives', style: text.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            for (final e in others.take(4))
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: AppCard(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                  onTap: () => context.push('/library/exercise/${e.slug}'),
                  child: Row(
                    children: [
                      Expanded(child: Text(e.name, style: text.titleMedium)),
                      Text(e.difficulty, style: text.bodySmall),
                      const Icon(Icons.chevron_right, size: 18, color: AppColors.textMuted),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _AddToWorkoutSheet extends ConsumerStatefulWidget {
  const _AddToWorkoutSheet({required this.exercise});

  final Exercise exercise;

  @override
  ConsumerState<_AddToWorkoutSheet> createState() => _AddToWorkoutSheetState();
}

class _AddToWorkoutSheetState extends ConsumerState<_AddToWorkoutSheet> {
  bool _busy = false;

  Future<void> _addToPlan(String planId) async {
    setState(() => _busy = true);
    try {
      final repo = ref.read(workoutRepositoryProvider);
      final plans = await repo.fetchPlans();
      final plan = plans.firstWhere((p) => p.id == planId);
      await repo.replacePlanExercises(planId, [
        ...plan.exercises,
        PlanExercise(
          id: '',
          exerciseId: widget.exercise.id,
          exerciseSlug: widget.exercise.slug,
          exerciseName: widget.exercise.name,
          sortOrder: plan.exercises.length,
          targetSets: widget.exercise.recommendedSets,
          targetReps: widget.exercise.recommendedReps,
          restSeconds: widget.exercise.restSeconds,
        ),
      ]);
      ref.invalidate(workoutPlansProvider);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(this.context).showSnackBar(
          SnackBar(content: Text('Added to ${plan.name}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(this.context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createNew() async {
    final nameController = TextEditingController(text: 'My workout');
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('New plan'),
        content: TextField(
          controller: nameController,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Plan name'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, nameController.text),
              child: const Text('Create')),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      final repo = ref.read(workoutRepositoryProvider);
      final plan = await repo.createPlan(
        name: name.trim(),
        initialExercises: [
          PlanExercise(
            id: '',
            exerciseId: widget.exercise.id,
            exerciseSlug: widget.exercise.slug,
            exerciseName: widget.exercise.name,
            sortOrder: 0,
            targetSets: widget.exercise.recommendedSets,
            targetReps: widget.exercise.recommendedReps,
            restSeconds: widget.exercise.restSeconds,
          ),
        ],
      );
      ref.invalidate(workoutPlansProvider);
      Analytics.capture('workout_saved', properties: {'plan': plan.name});
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(this.context)
            .showSnackBar(SnackBar(content: Text('Created ${plan.name}')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(this.context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final plans = ref.watch(workoutPlansProvider);
    final text = Theme.of(context).textTheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Add to workout plan', style: text.titleLarge),
            const SizedBox(height: AppSpacing.lg),
            if (_busy) const LinearProgressIndicator(),
            plans.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => Text('$e', style: text.bodySmall),
              data: (list) => list.isEmpty
                  ? Text('No plans yet — create one below.', style: text.bodyMedium)
                  : ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 260),
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          for (final plan in list)
                            ListTile(
                              leading: const Icon(Icons.fitness_center_outlined),
                              title: Text(plan.name),
                              subtitle: Text('${plan.exercises.length} exercises',
                                  style: text.bodySmall),
                              onTap: _busy ? null : () => _addToPlan(plan.id),
                            ),
                        ],
                      ),
                    ),
            ),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _createNew,
                icon: const Icon(Icons.add),
                label: const Text('Create new plan'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- providers --
final exerciseDetailProvider = FutureProvider.family<Exercise, String>((ref, slug) {
  final repo = ref.watch(contentRepositoryProvider);
  return repo.fetchExerciseDetail(slug);
});

final exerciseAlternativesProvider =
    FutureProvider.family<ExercisePage, ExerciseFilter>((ref, filter) {
  return ref.watch(contentRepositoryProvider).fetchExercises(filter);
});
