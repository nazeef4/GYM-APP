import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../core/analytics.dart';
import '../../core/errors.dart';
import '../../data/dto/workout_models.dart';
import '../../data/repositories/workout_repository.dart';
import '../../design/states.dart';
import '../../design/widgets.dart';

/// Workout plans list: suggested templates, custom plans, editor entry,
/// duplicate/delete, and start-workout (Workflow C entry).
class WorkoutPlansScreen extends ConsumerWidget {
  const WorkoutPlansScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plans = ref.watch(workoutPlansProvider);
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Workouts'),
        actions: [
          IconButton(
            tooltip: 'History',
            icon: const Icon(Icons.history),
            onPressed: () => context.push('/history'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _createPlan(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('New plan'),
      ),
      body: plans.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorState(
          message: e is AppException ? e.message : '$e',
          onRetry: () => ref.invalidate(workoutPlansProvider),
        ),
        data: (list) {
          if (list.isEmpty) {
            return EmptyState(
              icon: Icons.fitness_center_outlined,
              title: 'No workout plans yet',
              message: 'Create a plan or start from a suggested template.',
              actionLabel: 'Create plan',
              onAction: () => _createPlan(context, ref),
            );
          }
          final templates = list.where((p) => p.templateKey != null).toList();
          final custom = list.where((p) => p.templateKey == null).toList();

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(workoutPlansProvider),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, 100),
              children: [
                if (custom.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text('My plans', style: text.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  for (final plan in custom) _PlanCard(plan: plan),
                ],
                if (templates.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.lg),
                  Text('Suggested templates', style: text.titleMedium),
                  const SizedBox(height: AppSpacing.xs),
                  Text('Customize any template to make it yours.',
                      style: text.bodySmall),
                  const SizedBox(height: AppSpacing.sm),
                  for (final plan in templates) _PlanCard(plan: plan, isTemplate: true),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _createPlan(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('New workout plan'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'e.g. Upper body A'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, controller.text),
              child: const Text('Create')),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty || !context.mounted) return;
    try {
      await ref.read(workoutRepositoryProvider).createPlan(name: name.trim());
      ref.invalidate(workoutPlansProvider);
      Analytics.capture('workout_saved', properties: {'type': 'plan'});
    } on AppException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }
}

class _PlanCard extends ConsumerWidget {
  const _PlanCard({required this.plan, this.isTemplate = false});

  final WorkoutPlan plan;
  final bool isTemplate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AppCard(
        onTap: () => context.push('/workouts/plan/${plan.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(plan.name, style: text.titleMedium),
                ),
                if (isTemplate) const AppBadge(label: 'template', color: AppColors.primary),
                PopupMenuButton<String>(
                  tooltip: 'Plan options',
                  icon: const Icon(Icons.more_vert, size: 20),
                  color: AppColors.surfaceAlt,
                  onSelected: (action) => _handle(context, ref, action),
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'edit', child: Text('Edit exercises')),
                    const PopupMenuItem(value: 'duplicate', child: Text('Duplicate')),
                    const PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              plan.exercises.isEmpty
                  ? 'No exercises yet'
                  : '${plan.exercises.length} exercises · '
                      '${plan.exercises.fold<int>(0, (s, e) => s + e.targetSets)} total sets',
              style: text.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Start workout',
                    icon: Icons.play_arrow,
                    onPressed: plan.exercises.isEmpty
                        ? null
                        : () => _start(context, ref),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: () => context.push('/workouts/plan/${plan.id}'),
                  icon: const Icon(Icons.edit, size: 16),
                  label: const Text('Edit'),
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _start(BuildContext context, WidgetRef ref) async {
    try {
      final repo = ref.read(workoutRepositoryProvider);
      final session = await repo.startSession(
        title: plan.name,
        planId: plan.id,
        exerciseIds: plan.exercises.map((e) => e.exerciseId).toList(),
      );
      Analytics.capture('workout_started', properties: {'plan': plan.name});
      if (context.mounted) context.push('/session/${session.id}');
    } on AppException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _handle(BuildContext context, WidgetRef ref, String action) async {
    final repo = ref.read(workoutRepositoryProvider);
    try {
      switch (action) {
        case 'edit':
          context.push('/workouts/plan/${plan.id}');
        case 'duplicate':
          await repo.duplicatePlan(plan.id);
          ref.invalidate(workoutPlansProvider);
        case 'delete':
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              backgroundColor: AppColors.surface,
              title: Text('Delete ${plan.name}?'),
              content: const Text('This removes the plan. Your workout history stays.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    child: const Text('Cancel')),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Delete'),
                ),
              ],
            ),
          );
          if (confirmed == true) {
            await repo.deletePlan(plan.id);
            ref.invalidate(workoutPlansProvider);
          }
      }
    } on AppException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }
}
