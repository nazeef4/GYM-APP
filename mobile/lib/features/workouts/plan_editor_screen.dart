import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../core/errors.dart';
import '../../data/dto/exercise_models.dart';
import '../../data/dto/workout_models.dart';
import '../../data/repositories/content_repository.dart';
import '../../data/repositories/workout_repository.dart';
import '../../design/states.dart';
import '../../design/widgets.dart';

/// Plan editor: reorder, configure sets/reps/weight/rest, add & remove
/// exercises, save. All operations persist through the repository.
class PlanEditorScreen extends ConsumerStatefulWidget {
  const PlanEditorScreen({super.key, required this.planId});

  final String planId;

  @override
  ConsumerState<PlanEditorScreen> createState() => _PlanEditorScreenState();
}

class _PlanEditorScreenState extends ConsumerState<PlanEditorScreen> {
  List<PlanExercise> _items = [];
  final _nameController = TextEditingController();
  String get _name => _nameController.text;
  set _name(String v) => _nameController.text = v;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final plans = await ref.read(workoutRepositoryProvider).fetchPlans();
      final plan = plans.firstWhere(
        (p) => p.id == widget.planId,
        orElse: () => throw const NotFoundException('Plan not found.'),
      );
      setState(() {
        _nameController.text = plan.name;
        _items = List.of(plan.exercises);
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e is AppException ? e.message : '$e';
        _loading = false;
      });
    }
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final repo = ref.read(workoutRepositoryProvider);
      await repo.renamePlan(widget.planId, name: _name);
      await repo.replacePlanExercises(widget.planId, _items);
      ref.invalidate(workoutPlansProvider);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Plan saved')));
        context.pop();
      }
    } catch (e) {
      setState(() => _error = e is AppException ? e.message : '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _move(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _items.length) return;
    setState(() {
      final item = _items.removeAt(index);
      _items.insert(target, item);
    });
  }

  void _remove(int index) => setState(() => _items.removeAt(index));

  Future<void> _editSet(int index) async {
    final item = _items[index];
    final sets = TextEditingController(text: '${item.targetSets}');
    final reps = TextEditingController(text: '${item.targetReps}');
    final weight = TextEditingController(text: item.targetWeightKg?.toString() ?? '');
    final rest = TextEditingController(text: '${item.restSeconds}');

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(item.exerciseName),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                      controller: sets,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Sets')),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: TextField(
                      controller: reps,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Reps')),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: TextField(
                      controller: weight,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Weight (kg)')),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: TextField(
                      controller: rest,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Rest (s)')),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Save')),
        ],
      ),
    );

    if (saved != true) return;
    setState(() {
      _items[index] = item.copyWith(
        targetSets: int.tryParse(sets.text) ?? item.targetSets,
        targetReps: int.tryParse(reps.text) ?? item.targetReps,
        targetWeightKg: double.tryParse(weight.text) ?? item.targetWeightKg,
        restSeconds: int.tryParse(rest.text) ?? item.restSeconds,
      );
    });
  }

  Future<void> _addExercise() async {
    final selected = await context.push<Exercise>('/library?picker=1');
    if (selected == null) return;
    setState(() {
      _items.add(PlanExercise(
        id: '',
        exerciseId: selected.id,
        exerciseSlug: selected.slug,
        exerciseName: selected.name,
        sortOrder: _items.length,
        targetSets: selected.recommendedSets,
        targetReps: selected.recommendedReps,
        restSeconds: selected.restSeconds,
        thumbnailUrl: selected.thumbnailUrl,
      ));
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit plan'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save'),
          ),
        ],
      ),
      body: _loading
          ? const SkeletonList()
          : _error != null
              ? ErrorState(message: _error!, onRetry: _load)
              : ListView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  children: [
                    AppTextField(
                      label: 'Plan name',
                      controller: _nameController,
                      hint: 'Plan name',
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    if (_items.isEmpty)
                      const EmptyState(
                        icon: Icons.playlist_add,
                        title: 'No exercises yet',
                        message: 'Add exercises to build this workout.',
                      )
                    else
                      for (final (index, item) in _items.indexed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: AppCard(
                            padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                            child: Row(
                              children: [
                                Column(
                                  children: [
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(Icons.keyboard_arrow_up, size: 20),
                                      onPressed: index == 0 ? null : () => _move(index, -1),
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(Icons.keyboard_arrow_down, size: 20),
                                      onPressed: index == _items.length - 1
                                          ? null
                                          : () => _move(index, 1),
                                    ),
                                  ],
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(item.exerciseName, style: text.titleMedium),
                                      Text(
                                        '${item.targetSets}×${item.targetReps}'
                                        '${item.targetWeightKg != null ? ' @ ${item.targetWeightKg}kg' : ''}'
                                        ' · rest ${item.restSeconds}s',
                                        style: text.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Configure',
                                  icon: const Icon(Icons.tune, size: 20),
                                  onPressed: () => _editSet(index),
                                ),
                                IconButton(
                                  tooltip: 'Remove',
                                  icon: const Icon(Icons.close,
                                      size: 20, color: AppColors.danger),
                                  onPressed: () => _remove(index),
                                ),
                              ],
                            ),
                          ),
                        ),
                    const SizedBox(height: AppSpacing.sm),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _addExercise,
                        icon: const Icon(Icons.add),
                        label: const Text('Add exercise'),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                  ],
                ),
    );
  }
}
