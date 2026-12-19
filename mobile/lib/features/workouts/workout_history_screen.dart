import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/theme/app_theme.dart';
import '../../data/dto/workout_models.dart';
import '../../data/repositories/workout_repository.dart';
import '../../design/states.dart';

/// Workout history with monthly grouping, volume totals and streaks.
class WorkoutHistoryScreen extends ConsumerWidget {
  const WorkoutHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(workoutHistoryProvider);
    final text = Theme.of(context).textTheme;
    final monthFormat = DateFormat('MMMM yyyy');

    return Scaffold(
      appBar: AppBar(title: const Text('Workout history')),
      body: history.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorState(
          message: '$e',
          onRetry: () => ref.invalidate(workoutHistoryProvider),
        ),
        data: (entries) {
          if (entries.isEmpty) {
            return const EmptyState(
              icon: Icons.history,
              title: 'No workouts yet',
              message: 'Finish your first workout and it will show up here.',
            );
          }

          final byMonth = <String, List<WorkoutHistoryEntry>>{};
          for (final e in entries) {
            final key = monthFormat.format(e.workoutDate);
            (byMonth[key] ??= []).add(e);
          }

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(workoutHistoryProvider),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                _SummaryBar(entries: entries),
                const SizedBox(height: AppSpacing.lg),
                for (final month in byMonth.entries) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Text(month.key, style: text.titleMedium),
                  ),
                  for (final e in month.value)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: AppCard(
                        padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                        child: Row(
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(AppRadius.sm),
                              ),
                              child: Center(
                                child: Text(
                                  DateFormat('d').format(e.workoutDate),
                                  style: const TextStyle(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(e.title, style: text.titleMedium),
                                  Text(
                                    '${e.exerciseCount} exercises · ${e.setCount} sets · '
                                    '${_formatDuration(e.durationSeconds)}',
                                    style: text.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${e.totalVolumeKg.toStringAsFixed(0)} kg',
                                  style: text.titleMedium
                                      ?.copyWith(fontFamily: AppFonts.display),
                                ),
                                Text('volume', style: text.bodySmall),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  static String _formatDuration(int seconds) {
    final m = seconds ~/ 60;
    final h = m ~/ 60;
    return h > 0 ? '${h}h ${m % 60}m' : '${m}m';
  }
}

class _SummaryBar extends StatelessWidget {
  const _SummaryBar({required this.entries});

  final List<WorkoutHistoryEntry> entries;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final now = DateTime.now();
    final weekStart = now.subtract(const Duration(days: 7));
    final thisWeek = entries.where((e) => e.workoutDate.isAfter(weekStart)).length;
    final totalVolume =
        entries.fold<double>(0, (s, e) => s + e.totalVolumeKg);

    return AppCard(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _Metric(label: 'This week', value: '$thisWeek'),
          _Metric(label: 'Total workouts', value: '${entries.length}'),
          _Metric(
            label: 'Total volume',
            value: totalVolume >= 1000
                ? '${(totalVolume / 1000).toStringAsFixed(1)}t'
                : '${totalVolume.toStringAsFixed(0)}kg',
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        Text(value, style: text.titleLarge?.copyWith(fontFamily: AppFonts.display)),
        Text(label, style: text.bodySmall),
      ],
    );
  }
}
