import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app.dart';
import '../../app/theme/app_theme.dart';
import '../../core/analytics.dart';
import '../../core/auth_gate.dart';
import '../../core/errors.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/profile_repository.dart';
import '../../data/repositories/subscription_repository.dart';
import '../../design/states.dart';
import '../../design/widgets.dart';

/// Profile & settings: account info, goals, notification preferences,
/// theme, subscription status, account deletion (store requirement).
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final subscription = ref.watch(subscriptionStatusProvider);
    final prefs = ref.watch(notificationPrefsProvider);
    final text = Theme.of(context).textTheme;
    final themeMode = ref.watch(themeModeProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          // -------------------------------------------------- account ----
          profile.when(
            loading: () => const Skeleton(height: 88),
            error: (e, _) => AppCard(
              child: Column(
                children: [
                  Text(e is AppException ? e.message : 'Could not load profile',
                      style: text.bodySmall),
                  TextButton(
                    onPressed: () => ref.invalidate(profileProvider),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
            data: (p) => AppCard(
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: AppColors.primary.withValues(alpha: 0.2),
                    child: Text(
                      p.displayName.isNotEmpty ? p.displayName[0].toUpperCase() : '?',
                      style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.displayName, style: text.titleLarge),
                        Text(p.email, style: text.bodySmall),
                        if (p.experienceLevel != null)
                          Text(
                            '${p.experienceLevel} · ${p.trainingLocation ?? ''}',
                            style: text.bodySmall?.copyWith(color: AppColors.accent),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Edit profile',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _editProfile(context, ref, p),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // ---------------------------------------------- subscription ----
          subscription.when(
            loading: () => const Skeleton(height: 64),
            error: (_, __) => const SizedBox.shrink(),
            data: (status) => AppCard(
              onTap: status.isPremium
                  ? null
                  : () => context.push('/paywall?reason=profile'),
              child: Row(
                children: [
                  Icon(
                    status.isPremium ? Icons.workspace_premium : Icons.star_border,
                    color: status.isPremium ? AppColors.warning : AppColors.textMuted,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          status.isPremium ? 'Premium active' : 'Free plan',
                          style: text.titleMedium,
                        ),
                        Text(
                          status.isPremium
                              ? (status.expiresAt != null
                                  ? 'Renews ${status.expiresAt!.toLocal().toString().split(' ').first}'
                                  : 'Thank you for your support')
                              : 'Upgrade for full library & analytics',
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (!status.isPremium)
                    const Icon(Icons.chevron_right, color: AppColors.textMuted),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // ------------------------------------------- appearance --------
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Appearance', style: text.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                SegmentedButton<ThemeMode>(
                  segments: const [
                    ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                    ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                    ButtonSegment(value: ThemeMode.system, label: Text('System')),
                  ],
                  selected: {themeMode},
                  onSelectionChanged: (selection) =>
                      ref.read(themeModeProvider.notifier).set(selection.first),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // ------------------------------------------- notifications -----
          prefs.when(
            loading: () => const Skeleton(height: 160),
            error: (_, __) => const SizedBox.shrink(),
            data: (p) => AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Notifications', style: text.titleMedium),
                  const SizedBox(height: AppSpacing.xs),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text('Workout reminders'),
                    value: p.workoutReminders,
                    onChanged: (v) => ref
                        .read(notificationPrefsProvider.notifier)
                        .update((old) => old.copyWith(workoutReminders: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text('Streak reminders'),
                    value: p.streakReminders,
                    onChanged: (v) => ref
                        .read(notificationPrefsProvider.notifier)
                        .update((old) => old.copyWith(streakReminders: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text('Achievements'),
                    value: p.achievements,
                    onChanged: (v) => ref
                        .read(notificationPrefsProvider.notifier)
                        .update((old) => old.copyWith(achievements: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text('New exercise announcements'),
                    value: p.newExercises,
                    onChanged: (v) => ref
                        .read(notificationPrefsProvider.notifier)
                        .update((old) => old.copyWith(newExercises: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text('Subscription notices'),
                    value: p.subscription,
                    onChanged: (v) => ref
                        .read(notificationPrefsProvider.notifier)
                        .update((old) => old.copyWith(subscription: v)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // ------------------------------------------ body measurements --
          AppCard(
            onTap: () => _showMeasurements(context, ref),
            child: Row(
              children: [
                const Icon(Icons.straighten_outlined),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: Text('Body measurements', style: text.titleMedium)),
                const Icon(Icons.chevron_right, color: AppColors.textMuted),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // ------------------------------------------ account actions ----
          AppCard(
            onTap: () => _signOut(context, ref),
            child: Row(
              children: [
                const Icon(Icons.logout, color: AppColors.danger),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: Text('Sign out', style: text.titleMedium)),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            onTap: () => _deleteAccount(context, ref),
            child: Row(
              children: [
                const Icon(Icons.delete_outline, color: AppColors.danger),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text('Delete account', style: text.titleMedium?.copyWith(color: AppColors.danger)),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Center(
            child: Text('FlexAnatomy v1.0.0', style: text.bodySmall),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }

  Future<void> _editProfile(BuildContext context, WidgetRef ref, dynamic p) async {
    final nameCtrl = TextEditingController(text: p.displayName as String);
    final heightCtrl = TextEditingController(text: '${p.heightCm ?? ''}');
    final weightCtrl = TextEditingController(text: '${p.weightKg ?? ''}');

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Edit profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Display name')),
            const SizedBox(height: AppSpacing.sm),
            TextField(
                controller: heightCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Height (cm)')),
            const SizedBox(height: AppSpacing.sm),
            TextField(
                controller: weightCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Weight (kg)')),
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
    if (saved != true || !context.mounted) return;

    try {
      await ref.read(profileRepositoryProvider).updateProfile(
            (p as dynamic).copyWith(
              displayName: nameCtrl.text.trim(),
              heightCm: double.tryParse(heightCtrl.text),
              weightKg: double.tryParse(weightCtrl.text),
            ),
          );
      ref.invalidate(profileProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Profile updated')));
      }
    } on AppException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    await ref.read(authRepositoryProvider).signOut();
    ref.invalidate(profileProvider);
    ref.invalidate(subscriptionStatusProvider);
    if (context.mounted) context.go('/login');
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Delete account?'),
        content: const Text(
          'This permanently deletes your profile, workouts, plans and '
          'measurements. Subscription cancellation must be handled in your '
          'store settings. This action cannot be undone.',
        ),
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
    if (confirmed != true || !context.mounted) return;
    try {
      await ref.read(authRepositoryProvider).deleteAccount();
      if (context.mounted) context.go('/login');
    } on AppException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _showMeasurements(BuildContext context, WidgetRef ref) async {
    await showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (_) => const _MeasurementsSheet(),
    );
    ref.invalidate(measurementsProvider);
  }
}

class _MeasurementsSheet extends ConsumerStatefulWidget {
  const _MeasurementsSheet();

  @override
  ConsumerState<_MeasurementsSheet> createState() => _MeasurementsSheetState();
}

class _MeasurementsSheetState extends ConsumerState<_MeasurementsSheet> {
  final _weight = TextEditingController();
  final _waist = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _weight.dispose();
    _waist.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(profileRepositoryProvider).saveMeasurement(
            BodyMeasurement(
              measuredOn: DateTime.now(),
              weightKg: double.tryParse(_weight.text),
              waistCm: double.tryParse(_waist.text),
            ),
          );
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(this.context)
            .showSnackBar(const SnackBar(content: Text('Measurement saved')));
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(this.context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final measurements = ref.watch(measurementsProvider);
    final text = Theme.of(context).textTheme;

    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.xl,
        right: AppSpacing.xl,
        top: AppSpacing.xl,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Body measurements', style: text.titleLarge),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Optional — tracked privately on your account. Values are never '
            'sent to analytics.',
            style: text.bodySmall,
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _weight,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Weight (kg)'),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: TextField(
                  controller: _waist,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Waist (cm)'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(label: 'Save measurement', loading: _saving, onPressed: _save),
          const SizedBox(height: AppSpacing.lg),
          measurements.when(
            loading: () => const SizedBox(height: 40),
            error: (_, __) => const SizedBox.shrink(),
            data: (list) => list.isEmpty
                ? Text('No measurements recorded yet.', style: text.bodySmall)
                : ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 180),
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final m in list.take(8))
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              '${m.measuredOn.day}/${m.measuredOn.month}/${m.measuredOn.year}',
                              style: text.bodyMedium,
                            ),
                            trailing: Text(
                              [
                                if (m.weightKg != null) '${m.weightKg} kg',
                                if (m.waistCm != null) '${m.waistCm} cm waist',
                              ].join(' · '),
                              style: text.bodySmall,
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------- providers --
final notificationPrefsProvider =
    AsyncNotifierProvider<NotificationPrefsNotifier, NotificationPrefs>(
        NotificationPrefsNotifier.new);

class NotificationPrefsNotifier extends AsyncNotifier<NotificationPrefs> {
  @override
  Future<NotificationPrefs> build() async {
    final repo = ref.watch(profileRepositoryProvider);
    final json = await repo.fetchPreferences();
    if (json == null) return const NotificationPrefs();
    return NotificationPrefs.fromJson(json);
  }

  Future<void> update(NotificationPrefs Function(NotificationPrefs) transform) async {
    final current = state.valueOrNull ?? const NotificationPrefs();
    final next = transform(current);
    state = AsyncValue.data(next);
    try {
      await ref.read(profileRepositoryProvider).savePreferences(next.toJson());
    } catch (_) {
      state = AsyncValue.data(current); // revert on failure
    }
  }
}

/// Marks onboarding as viewed for analytics (called from onboarding finish).
void trackOnboardingCompleted() =>
    Analytics.capture('onboarding_completed');
