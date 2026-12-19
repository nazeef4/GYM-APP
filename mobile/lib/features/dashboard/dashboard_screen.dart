import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../core/errors.dart';
import '../../data/dto/exercise_models.dart';
import '../../data/dto/user_models.dart';
import '../../data/dto/workout_models.dart';
import '../../data/remote/api_client.dart';
import '../../data/repositories/content_repository.dart';
import '../../data/repositories/profile_repository.dart';
import '../../data/repositories/workout_repository.dart';
import '../../data/supabase/supabase_service.dart';
import '../../design/states.dart';
import '../../design/widgets.dart';

/// Personalized dashboard: welcome, goal, weekly activity, streak, totals,
/// recent workouts, recommendations and progress charts (Workflow D).
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(dashboardSummaryProvider);
    final profile = ref.watch(profileProvider);
    final goals = ref.watch(goalsProvider);
    final history = ref.watch(workoutHistoryProvider);
    final text = Theme.of(context).textTheme;
    final guest = SupabaseService.auth.currentSession == null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Home'),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            tooltip: 'Reminders',
            onPressed: () => context.push('/profile'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(dashboardSummaryProvider);
          ref.invalidate(workoutHistoryProvider);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.xl),
          children: [
            // ------------------------------------------------ welcome ----
            Text(
              profile.when(
                data: (p) => 'Hey, ${p.displayName.split(' ').first}',
                loading: () => 'Welcome',
                error: (_, __) => 'Welcome',
              ),
              style: text.displayMedium?.copyWith(fontFamily: AppFonts.display),
            ),
            const SizedBox(height: AppSpacing.xs),
            goals.when(
              data: (list) {
                if (list.isEmpty) {
                  return Text('Set a goal to personalize your training.',
                      style: text.bodySmall);
                }
                final primary = list.where((g) => g.isPrimary).firstOrNull ?? list.first;
                return Text(
                  'Goal: ${primary.goalType.replaceAll('_', ' ')}',
                  style: text.bodySmall?.copyWith(color: AppColors.accent),
                );
              },
              loading: () => const SizedBox(height: 14),
              error: (_, __) => const SizedBox.shrink(),
            ),
            const SizedBox(height: AppSpacing.xl),

            if (guest) ...[
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('You are browsing as a guest', style: text.titleMedium),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Create a free account to track workouts, save favorites '
                      'and sync across devices.',
                      style: text.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppButton(
                      label: 'Create account',
                      onPressed: () => context.push('/register'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],

            // ------------------------------------------------ stats -----
            summary.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
                child: Skeleton(height: 120),
              ),
              error: (e, _) => AppCard(
                child: Column(
                  children: [
                    Text(e is AppException ? e.message : 'Could not load stats',
                        style: text.bodySmall),
                    const SizedBox(height: AppSpacing.sm),
                    TextButton(
                      onPressed: () => ref.invalidate(dashboardSummaryProvider),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
              data: (s) => _StatsGrid(summary: s),
            ),
            const SizedBox(height: AppSpacing.lg),

            // ------------------------------------------ weekly chart ----
            Text('Weekly workouts', style: text.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            history.when(
              loading: () => const Skeleton(height: 140),
              error: (_, __) => const SizedBox(height: 140),
              data: (entries) => AppCard(
                child: SizedBox(
                  height: 140,
                  child: _WeeklyBarChart(entries: entries),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // --------------------------------------- recent workouts ----
            Row(
              children: [
                Expanded(child: Text('Recent workouts', style: text.titleMedium)),
                TextButton(
                  onPressed: () => context.push('/history'),
                  child: const Text('See all'),
                ),
              ],
            ),
            history.when(
              loading: () => const Skeleton(height: 64),
              error: (_, __) => const SizedBox.shrink(),
              data: (entries) {
                if (entries.isEmpty) {
                  return AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('No workouts yet', style: text.titleMedium),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Pick a plan and start your first session — it takes '
                          'two minutes.',
                          style: text.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppButton(
                          label: 'Browse workout plans',
                          variant: AppButtonVariant.secondary,
                          onPressed: () => context.go('/workouts'),
                        ),
                      ],
                    ),
                  );
                }
                return Column(
                  children: [
                    for (final e in entries.take(4))
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: AppCard(
                          padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                          child: Row(
                            children: [
                              const Icon(Icons.fitness_center, size: 18,
                                  color: AppColors.accent),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(e.title, style: text.titleMedium),
                                    Text(
                                      '${e.workoutDate.day}/${e.workoutDate.month} · '
                                      '${e.exerciseCount} exercises',
                                      style: text.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              Text('${e.totalVolumeKg.toStringAsFixed(0)} kg',
                                  style: text.labelLarge),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: AppSpacing.lg),

            // -------------------------------------- muscle distribution --
            Text('Muscle focus this week', style: text.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            summary.when(
              loading: () => const Skeleton(height: 40),
              error: (_, __) => const SizedBox.shrink(),
              data: (s) {
                if (s.musclesTrainedThisWeek.isEmpty) {
                  return AppCard(
                    child: Text(
                      'Train a muscle group to see your distribution here.',
                      style: text.bodySmall,
                    ),
                  );
                }
                return AppCard(
                  child: Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final slug in s.musclesTrainedThisWeek)
                        AppChip(label: slug.replaceAll('-', ' '), selected: true),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: AppSpacing.lg),

            // ------------------------------------------- recommendations -
            Text('Recommended for you', style: text.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Based on your goals, equipment and recently trained muscles.',
              style: text.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            const _Recommendations(),
          ],
        ),
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.summary});

  final DashboardSummary summary;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final items = [
      ('This week', '${summary.weeklyWorkouts}', Icons.calendar_today_outlined),
      ('Streak', '${summary.currentStreak}d', Icons.local_fire_department_outlined),
      ('Total', '${summary.totalWorkouts}', Icons.fitness_center_outlined),
      (
        'Volume',
        summary.totalVolumeKg >= 1000
            ? '${(summary.totalVolumeKg / 1000).toStringAsFixed(1)}t'
            : summary.totalVolumeKg.toStringAsFixed(0),
        Icons.scale_outlined,
      ),
    ];

    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: AppSpacing.sm,
      childAspectRatio: 0.95,
      children: [
        for (final (label, value, icon) in items)
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 16, color: AppColors.primary),
                const SizedBox(height: 4),
                Text(value,
                    style: text.titleMedium?.copyWith(fontFamily: AppFonts.display)),
                Text(label, style: text.labelSmall, maxLines: 1),
              ],
            ),
          ),
      ],
    );
  }
}

class _WeeklyBarChart extends StatelessWidget {
  const _WeeklyBarChart({required this.entries});

  final List<WorkoutHistoryEntry> entries;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final days = List.generate(7, (i) {
      final day = DateTime(now.year, now.month, now.day).subtract(Duration(days: 6 - i));
      final count = entries.where((e) {
        final d = DateTime(
          e.workoutDate.year,
          e.workoutDate.month,
          e.workoutDate.day,
        );
        return d == day;
      }).length;
      return (day, count);
    });
    final maxCount = days.fold<int>(1, (m, d) => d.$2 > m ? d.$2 : m);
    const labels = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final (i, day) in days.indexed)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (day.$2 > 0)
                    Text('${day.$2}',
                        style: const TextStyle(fontSize: 10, color: AppColors.accent)),
                  const SizedBox(height: 4),
                  AnimatedContainer(
                    duration: AppDurations.normal,
                    height: 8 + 70 * (day.$2 / maxCount),
                    decoration: BoxDecoration(
                      color: day.$2 > 0 ? AppColors.primary : AppColors.surfaceAlt,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(labels[i], style: Theme.of(context).textTheme.labelSmall),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Transparent rule-based recommendations (no black-box AI — PRD §11):
/// equipment ∩ goal-muscle ∩ not-recently-trained, ordered by popularity.
class _Recommendations extends ConsumerWidget {
  const _Recommendations();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recs = ref.watch(recommendationsProvider);

    return recs.when(
      loading: () => const Skeleton(height: 84),
      error: (_, __) => const SizedBox.shrink(),
      data: (list) {
        if (list.isEmpty) return const SizedBox.shrink();
        return SizedBox(
          height: 130,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final e in list)
                SizedBox(
                  width: 220,
                  child: Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.md),
                    child: AppCard(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      onTap: () => context.push('/library/exercise/${e.slug}'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.name,
                            style: Theme.of(context).textTheme.titleMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            e.primaryMuscles.isNotEmpty
                                ? e.primaryMuscles.first.name
                                : e.difficulty,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const Spacer(),
                          Row(
                            children: [
                              AppBadge(label: e.difficulty, color: AppColors.primary),
                              if (e.isPremium) ...[
                                const SizedBox(width: 6),
                                const AppBadge(label: 'PRO', color: AppColors.warning),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

// --------------------------------------------------------------- providers --
/// Dashboard aggregates from the /v1/dashboard endpoint.
final dashboardSummaryProvider = FutureProvider<DashboardSummary>((ref) async {
  final api = ref.watch(apiClientProvider);
  final json = await api.getJson('/dashboard');
  return DashboardSummary.fromJson(json);
});

/// Rule-based recommendations:
/// 1. exclude exercises whose primary muscles were trained in the last 7 days
/// 2. keep only exercises whose equipment intersects the user's equipment
/// 3. order by popularity, take 8
final recommendationsProvider = FutureProvider<List<Exercise>>((ref) async {
  final content = ref.watch(contentRepositoryProvider);
  final history = ref.watch(workoutHistoryProvider).valueOrNull ?? const [];
  final prefs = ref.watch(userEquipmentProvider).valueOrNull ?? const <String>{};

  final recentMuscles = <String>{};
  final cutoff = DateTime.now().subtract(const Duration(days: 7));
  for (final h in history) {
    if (h.workoutDate.isAfter(cutoff)) recentMuscles.addAll(h.muscleSlugs);
  }

  final page = await content.fetchExercises(const ExerciseFilter(pageSize: 60));
  final filtered = page.exercises.where((e) {
    if (e.primaryMuscles.any((m) => recentMuscles.contains(m.slug))) return false;
    if (prefs.isNotEmpty && prefs.contains('none') == false) {
      final owned = e.equipment.map((eq) => eq.slug).toSet();
      if (owned.intersection(prefs).isEmpty && !e.equipment.any((eq) => eq.slug == 'none')) {
        return false;
      }
    }
    return true;
  }).toList()
    ..sort((a, b) => b.popularityScore.compareTo(a.popularityScore));

  return filtered.take(8).toList();
});

/// User's preferred equipment set from onboarding preferences.
final userEquipmentProvider = FutureProvider<Set<String>>((ref) async {
  final prefs = await ref.watch(profileRepositoryProvider).fetchPreferences();
  final list = prefs?['preferred_equipment'];
  if (list is List) return list.map((e) => e.toString()).toSet();
  return const {'none'};
});
