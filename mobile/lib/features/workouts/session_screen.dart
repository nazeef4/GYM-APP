import 'dart:async';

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

/// Active workout session (Workflow C): log sets with weight/reps, compare
/// with last workout, rest timer, pause/resume, finish → history.
class SessionScreen extends ConsumerStatefulWidget {
  const SessionScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  ConsumerState<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends ConsumerState<SessionScreen> {
  WorkoutSession? _session;
  bool _loading = true;
  String? _error;
  bool _paused = false;
  bool _busy = false;

  Timer? _restTimer;
  int _restRemaining = 0;

  final Map<String, List<SetEntry>> _previous = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _restTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final session =
          await ref.read(workoutRepositoryProvider).fetchSession(widget.sessionId);
      if (!mounted) return;
      setState(() {
        _session = session;
        _paused = session.status == 'paused';
        _loading = false;
      });
      _warmPrevious(session);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is AppException ? e.message : '$e';
        _loading = false;
      });
    }
  }

  Future<void> _warmPrevious(WorkoutSession session) async {
    final repo = ref.read(workoutRepositoryProvider);
    for (final se in session.exercises) {
      final prev = await repo.previousSetsForExercise(se.exerciseId);
      if (prev.isNotEmpty && mounted) {
        setState(() => _previous[se.exerciseId] = prev);
      }
    }
  }

  Future<void> _logSet(SessionExercise se, {bool warmup = false}) async {
    final nextSetNumber = se.sets.length + 1;
    final prev = _previous[se.exerciseId];
    final prevSet = (prev != null && prev.isNotEmpty) ? prev.last : null;
    final repsCtrl = TextEditingController(text: '${prevSet?.reps ?? 10}');
    final weightCtrl = TextEditingController(text: '${prevSet?.weightKg ?? 0}');

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Set $nextSetNumber — ${se.exerciseName}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (prevSet != null)
              Text(
                'Last time: ${prevSet.reps} reps × ${prevSet.weightKg} kg',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: repsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Reps'),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: TextField(
                    controller: weightCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Weight (kg)'),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Log set'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final reps = int.tryParse(repsCtrl.text) ?? 0;
    final weight = double.tryParse(weightCtrl.text) ?? 0;
    if (reps <= 0 || reps > 1000 || weight < 0 || weight > 1000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter valid reps and weight.')),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final entry = await ref.read(workoutRepositoryProvider).recordSet(
            sessionExerciseId: se.id,
            setNumber: nextSetNumber,
            reps: reps,
            weightKg: weight,
            isWarmup: warmup,
          );
      if (!mounted) return;
      setState(() {
        _session = _session?.withUpdatedSets(se.id, [...se.sets, entry]);
      });
      _startRest(se.restSeconds > 0 ? se.restSeconds : 60);
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _startRest(int seconds) {
    _restTimer?.cancel();
    setState(() => _restRemaining = seconds);
    _restTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_restRemaining <= 1) {
        timer.cancel();
        if (mounted) setState(() => _restRemaining = 0);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Rest complete — next set!'),
              duration: Duration(seconds: 2),
            ),
          );
        }
      } else if (mounted) {
        setState(() => _restRemaining--);
      } else {
        timer.cancel();
      }
    });
  }

  void _cancelRest() {
    _restTimer?.cancel();
    setState(() => _restRemaining = 0);
  }

  Future<void> _togglePause() async {
    final repo = ref.read(workoutRepositoryProvider);
    try {
      if (_paused) {
        await repo.resumeSession(widget.sessionId);
      } else {
        await repo.pauseSession(widget.sessionId);
      }
      if (mounted) setState(() => _paused = !_paused);
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _deleteSet(SessionExercise se, SetEntry set) async {
    try {
      // refetch to resolve the server id of this set
      final fresh = await ref.read(workoutRepositoryProvider).fetchSession(widget.sessionId);
      final freshSe = fresh.exercises.where((e) => e.id == se.id).firstOrNull;
      final match = freshSe?.sets
          .where((s) => s.setNumber == set.setNumber)
          .firstOrNull;
      if (match != null && match.id != null) {
        await ref.read(workoutRepositoryProvider).deleteSet(match.id!);
      }
      if (mounted) {
        setState(() {
          final sets = List<SetEntry>.from(se.sets)..remove(set);
          _session = _session?.withUpdatedSets(se.id, sets);
        });
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _finish() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Finish workout?'),
        content: const Text('Your sets, volume and duration will be saved to history.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Keep going')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Finish')),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      await ref.read(workoutRepositoryProvider).syncOfflineSets();
      final history =
          await ref.read(workoutRepositoryProvider).completeSession(widget.sessionId);
      Analytics.capture('workout_completed', properties: {
        'volume_kg': history.totalVolumeKg,
        'sets': history.setCount,
      });
      ref.invalidate(workoutHistoryProvider);
      ref.invalidate(workoutPlansProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Workout saved — ${history.totalVolumeKg.toStringAsFixed(0)} kg '
              'across ${history.setCount} sets',
            ),
          ),
        );
        context.go('/history');
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: SkeletonList());
    if (_error != null || _session == null) {
      return Scaffold(
        appBar: AppBar(),
        body: ErrorState(message: _error ?? 'Workout not found.', onRetry: _load),
      );
    }

    final session = _session!;
    final text = Theme.of(context).textTheme;
    final totalVolume = VolumeCalculator.sessionTotal(session.exercises);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go('/workouts'); // workout stays active
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(session.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: [
            IconButton(
              tooltip: _paused ? 'Resume' : 'Pause',
              icon: Icon(_paused ? Icons.play_arrow : Icons.pause),
              onPressed: _togglePause,
            ),
          ],
        ),
        body: Column(
          children: [
            if (_paused)
              Container(
                width: double.infinity,
                color: AppColors.warning.withValues(alpha: 0.18),
                padding: const EdgeInsets.all(AppSpacing.md),
                child: const Text(
                  'Workout paused — tap play to resume',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.warning, fontWeight: FontWeight.w600),
                ),
              ),
            Container(
              color: AppColors.surface,
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg, vertical: AppSpacing.md),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _SummaryChip(
                      label: 'Volume', value: '${totalVolume.toStringAsFixed(0)} kg'),
                  _SummaryChip(
                    label: 'Sets',
                    value:
                        '${session.exercises.fold<int>(0, (s, e) => s + e.sets.length)}',
                  ),
                  _SummaryChip(label: 'Exercises', value: '${session.exercises.length}'),
                ],
              ),
            ),
            if (_restRemaining > 0)
              Container(
                color: _restRemaining <= 5
                    ? AppColors.danger.withValues(alpha: 0.25)
                    : AppColors.primary.withValues(alpha: 0.15),
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
                child: Row(
                  children: [
                    const Icon(Icons.timer_outlined, size: 18),
                    const SizedBox(width: AppSpacing.sm),
                    Text('Rest $_restRemaining s', style: text.titleMedium),
                    const Spacer(),
                    TextButton(onPressed: _cancelRest, child: const Text('Skip')),
                  ],
                ),
              ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  for (final se in session.exercises)
                    _ExerciseBlock(
                      exercise: se,
                      previous: _previous[se.exerciseId],
                      busy: _busy || _paused,
                      onLogSet: (warmup) => _logSet(se, warmup: warmup),
                      onDeleteSet: (set) => _deleteSet(se, set),
                    ),
                  const SizedBox(height: 90),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: AppButton(
              label: 'Finish workout',
              icon: Icons.check,
              loading: _busy,
              onPressed: _finish,
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        Text(value, style: text.titleMedium?.copyWith(fontFamily: AppFonts.display)),
        Text(label, style: text.bodySmall),
      ],
    );
  }
}

class _ExerciseBlock extends StatelessWidget {
  const _ExerciseBlock({
    required this.exercise,
    required this.previous,
    required this.busy,
    required this.onLogSet,
    required this.onDeleteSet,
  });

  final SessionExercise exercise;
  final List<SetEntry>? previous;
  final bool busy;
  final void Function(bool warmup) onLogSet;
  final void Function(SetEntry set) onDeleteSet;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(exercise.exerciseName, style: text.titleMedium),
            if (previous != null && previous!.isNotEmpty)
              Text(
                'Last time: ${previous!.map((s) => '${s.reps}×${s.weightKg.toStringAsFixed(0)}').join(', ')}',
                style: text.bodySmall,
              ),
            const SizedBox(height: AppSpacing.md),
            for (final set in exercise.sets)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 11,
                      backgroundColor: AppColors.accent,
                      child: Icon(Icons.check, size: 13, color: Colors.black),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text('Set ${set.setNumber}', style: text.bodyMedium),
                    const Spacer(),
                    Text(
                      '${set.reps} reps × ${set.weightKg.toStringAsFixed(1)} kg',
                      style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Delete set',
                      icon: const Icon(Icons.close, size: 16, color: AppColors.textMuted),
                      onPressed: busy ? null : () => onDeleteSet(set),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: busy ? null : () => onLogSet(false),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Log set'),
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                OutlinedButton(
                  onPressed: busy ? null : () => onLogSet(true),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 42),
                    foregroundColor: AppColors.warning,
                  ),
                  child: const Text('Warm-up'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
