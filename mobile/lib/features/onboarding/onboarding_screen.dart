import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../core/auth_gate.dart';
import '../../core/errors.dart';
import '../../data/dto/user_models.dart';
import '../../data/repositories/profile_repository.dart';
import '../../design/widgets.dart';

const _experienceLevels = [
  ('beginner', 'Beginner', 'New to structured training'),
  ('intermediate', 'Intermediate', 'Training consistently for 6–24 months'),
  ('advanced', 'Advanced', '2+ years of consistent training'),
];

const _goals = [
  ('muscle_building', 'Muscle building', Icons.fitness_center),
  ('weight_management', 'Weight management', Icons.monitor_weight_outlined),
  ('strength', 'Strength', Icons.armflex_outlined),
  ('general_fitness', 'General fitness', Icons.favorite_outline),
  ('endurance', 'Endurance', Icons.directions_run_outlined),
  ('flexibility', 'Flexibility', Icons.self_improvement_outlined),
];

const _equipment = [
  'none',
  'dumbbells',
  'barbell',
  'resistance-bands',
  'cable-machine',
  'weight-machine',
  'pull-up-bar',
  'kettlebell',
];

const _frequencies = [2, 3, 4, 5, 6];
const _durations = [20, 30, 45, 60, 90];

/// Onboarding wizard — collects profile, goals and preferences (all sensitive
/// fields optional per PRD §4). Finish persists to RLS-protected tables.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  int _step = 0;
  static const _totalSteps = 6;

  // step 0 — profile basics (optional)
  String _name = '';
  DateTime? _dob;
  double? _height;
  double? _weight;

  // step 1 — experience
  String _experience = 'beginner';

  // step 2 — goals
  final Set<String> _goals = {'general_fitness'};
  String? _primaryGoal;

  // step 3 — equipment
  final Set<String> _equipment = {'none'};

  // step 4 — schedule + location
  int _frequency = 3;
  int _duration = 45;
  String _location = 'gym';

  // step 5 — limitations (optional)
  final _limitations = TextEditingController();

  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _primaryGoal ??= _goals.first;
  }

  @override
  void dispose() {
    _limitations.dispose();
    super.dispose();
  }

  Future<void> _finish({bool skipped = false}) async {
    if (skipped) {
      ref.read(onboardingSkippedProvider.notifier).skip();
      context.go('/home');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final repo = ref.read(profileRepositoryProvider);
      final profile = await repo.fetchProfile();
      await repo.updateProfile(
        profile.copyWith(
          displayName: _name.trim().isEmpty ? profile.displayName : _name.trim(),
          dateOfBirth: _dob,
          heightCm: _height,
          weightKg: _weight,
          experienceLevel: _experience,
          trainingLocation: _location,
        ),
      );
      await repo.saveGoals(_goals.toList(), primary: _primaryGoal ?? _goals.first);
      await repo.savePreferences({
        'weekly_workout_frequency': _frequency,
        'preferred_workout_duration_min': _duration,
        'preferred_equipment': _equipment.toList(),
      });
      if (_limitations.text.trim().isNotEmpty) {
        await repo.savePreferences({'limitations': _limitations.text.trim()});
      }
      ref.read(onboardingSkippedProvider.notifier).reset();
      if (mounted) context.go('/home');
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _next() {
    if (_step < _totalSteps - 1) {
      setState(() => _step++);
    } else {
      _finish();
    }
  }

  void _back() {
    if (_step > 0) setState(() => _step--);
    else context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('Step ${_step + 1} of $_totalSteps'),
          leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: _back),
          actions: [
            TextButton(
              onPressed: _saving ? null : () => _finish(skipped: true),
              child: const Text('Skip'),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: LinearProgressIndicator(value: (_step + 1) / _totalSteps),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: switch (_step) {
                    0 => _buildBasics(text),
                    1 => _buildExperience(text),
                    2 => _buildGoals(text),
                    3 => _buildEquipment(text),
                    4 => _buildSchedule(text),
                    _ => _buildLimitations(text),
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_error != null) ...[
                      Text(_error!,
                          style: const TextStyle(color: AppColors.danger, fontSize: 13)),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    AppButton(
                      label: _step == _totalSteps - 1 ? 'Finish' : 'Continue',
                      loading: _saving,
                      onPressed: _next,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBasics(TextTheme text) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('About you', style: text.headlineSmall),
        const SizedBox(height: AppSpacing.xs),
        Text('All fields here are optional — skip anything you prefer not to share.',
            style: text.bodySmall),
        const SizedBox(height: AppSpacing.xl),
        AppTextField(
          label: 'Display name (optional)',
          controller: null,
          hint: 'Name',
          prefixIcon: Icons.person_outline,
          onChanged: (v) => _name = v,
        ),
        const SizedBox(height: AppSpacing.lg),
        AppCard(
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.cake_outlined),
            title: Text(_dob == null ? 'Date of birth (optional)' : _formatDate(_dob!)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              final now = DateTime.now();
              final picked = await showDatePicker(
                context: context,
                initialDate: DateTime(now.year - 25),
                firstDate: DateTime(now.year - 100),
                lastDate: DateTime(now.year - 13),
              );
              if (picked != null) setState(() => _dob = picked);
            },
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: AppCard(
                child: Column(
                  children: [
                    Text('Height (cm)', style: text.bodySmall),
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(hintText: '175', isDense: true),
                      onChanged: (v) => _height = double.tryParse(v),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: AppCard(
                child: Column(
                  children: [
                    Text('Weight (kg)', style: text.bodySmall),
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(hintText: '72', isDense: true),
                      onChanged: (v) => _weight = double.tryParse(v),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildExperience(TextTheme text) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Your experience', style: text.headlineSmall),
        const SizedBox(height: AppSpacing.xs),
        Text('This shapes exercise difficulty suggestions.', style: text.bodySmall),
        const SizedBox(height: AppSpacing.xl),
        for (final (value, title, subtitle) in _experienceLevels)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: AppCard(
              selected: _experience == value,
              onTap: () => setState(() => _experience = value),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: text.titleMedium),
                        Text(subtitle, style: text.bodySmall),
                      ],
                    ),
                  ),
                  if (_experience == value)
                    const Icon(Icons.check_circle, color: AppColors.accent),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildGoals(TextTheme text) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('What are your goals?', style: text.headlineSmall),
        const SizedBox(height: AppSpacing.xs),
        Text('Pick at least one. Long-press one to make it your primary goal.',
            style: text.bodySmall),
        const SizedBox(height: AppSpacing.xl),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final (slug, label, icon) in _goals)
              AppChip(
                label: label,
                selected: _goals.contains(slug),
                leading: Icon(icon, size: 16),
                onTap: () => setState(() {
                  if (!_goals.remove(slug)) {
                    _goals.add(slug);
                    _primaryGoal ??= slug;
                  } else if (_primaryGoal == slug) {
                    _primaryGoal = _goals.isNotEmpty ? _goals.first : null;
                  }
                }),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        if (_goals.isNotEmpty) ...[
          Text('Primary goal', style: text.labelLarge),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              for (final slug in _goals)
                AppChip(
                  label: _goals.firstWhere((g) => g == slug).replaceAll('_', ' '),
                  selected: _primaryGoal == slug,
                  onTap: () => setState(() => _primaryGoal = slug),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildEquipment(TextTheme text) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Available equipment', style: text.headlineSmall),
        const SizedBox(height: AppSpacing.xs),
        Text('We will only suggest exercises you can actually perform.',
            style: text.bodySmall),
        const SizedBox(height: AppSpacing.xl),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final slug in _equipment)
              AppChip(
                label: slug.replaceAll('-', ' '),
                selected: _equipment.contains(slug),
                onTap: () => setState(() {
                  if (!_equipment.remove(slug)) _equipment.add(slug);
                  if (_equipment.isEmpty) _equipment.add('none');
                }),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildSchedule(TextTheme text) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Your schedule', style: text.headlineSmall),
        const SizedBox(height: AppSpacing.xl),
        Text('Workouts per week', style: text.labelLarge),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            for (final f in _frequencies)
              AppChip(
                label: '$f×',
                selected: _frequency == f,
                onTap: () => setState(() => _frequency = f),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        Text('Session length', style: text.labelLarge),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            for (final d in _durations)
              AppChip(
                label: '$d min',
                selected: _duration == d,
                onTap: () => setState(() => _duration = d),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        Text('Training location', style: text.labelLarge),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            AppChip(
              label: 'Home',
              selected: _location == 'home',
              onTap: () => setState(() => _location = 'home'),
            ),
            AppChip(
              label: 'Gym',
              selected: _location == 'gym',
              onTap: () => setState(() => _location = 'gym'),
            ),
            AppChip(
              label: 'Both',
              selected: _location == 'both',
              onTap: () => setState(() => _location = 'both'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLimitations(TextTheme text) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Anything we should know?', style: text.headlineSmall),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Optional: note any limitations so we can flag alternatives. '
          'This is not medical advice — consult a professional for injuries.',
          style: text.bodySmall,
        ),
        const SizedBox(height: AppSpacing.xl),
        TextField(
          controller: _limitations,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: 'e.g. left shoulder sensitivity, prefer low-impact…',
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.surface.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Text(
            'Your data stays private to your account (protected by database '
            'row-level security) and can be deleted any time from Profile → '
            'Delete account.',
            style: text.bodySmall,
          ),
        ),
      ],
    );
  }

  static String _formatDate(DateTime d) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }
}
