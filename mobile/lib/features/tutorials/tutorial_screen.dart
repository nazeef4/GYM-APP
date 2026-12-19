import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../app/theme/app_theme.dart';
import '../../core/analytics.dart';
import '../../data/dto/exercise_models.dart';
import '../../data/repositories/content_repository.dart';
import '../../design/states.dart';
import '../../design/widgets.dart';
import '../anatomy/anatomy_bridge.dart';
import '../exercises/exercise_detail_screen.dart';

/// 3D animated exercise tutorial (Workflow B): animation playback controls,
/// speed / slow-motion, camera presets, step-by-step content.
class TutorialScreen extends ConsumerStatefulWidget {
  const TutorialScreen({super.key, required this.exerciseSlug});

  final String exerciseSlug;

  @override
  ConsumerState<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends ConsumerState<TutorialScreen> {
  late final AnatomyBridge _bridge;
  WebViewController? _webViewController;
  bool _attached = false;
  bool _loadingModel = true;

  String _state = 'idle';
  double _time = 0;
  double _duration = 1;
  double _speed = 1;
  String? _view;

  @override
  void initState() {
    super.initState();
    Analytics.capture('tutorial_started', properties: {'exercise': widget.exerciseSlug});
    _bridge = AnatomyBridge();
    _webViewController = AnatomyBridge.createController(
      onEvent: (event) {
        switch (event) {
          case BridgeReadyEvent():
            _bridge.markReady();
            _loadExercise();
          case AnimationStateEvent(:final state, :final time, :final duration):
            setState(() {
              _state = state;
              _time = time;
              _duration = duration <= 0 ? 1 : duration;
            });
            if (state == 'playing' && time >= duration - 0.05) {
              Analytics.capture('tutorial_completed',
                  properties: {'exercise': widget.exerciseSlug});
            }
          case ModelLoadedEvent():
            setState(() => _loadingModel = false);
          case FallbackEvent():
          case BridgeErrorEvent(:final message, :final code):
            setState(() {
              _loadingModel = false;
              if (code == 'webgl_unavailable') _view = '3d-unavailable';
            });
            if (code == 'model_load_failed') {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(message)),
              );
            }
          default:
            break;
        }
      },
    );
    _webViewController!.loadFlutterAsset('assets/web/anatomy/index.html');
  }

  Future<void> _loadExercise() async {
    try {
      final exercise =
          await ref.read(contentRepositoryProvider).fetchExerciseDetail(widget.exerciseSlug);
      final category = _categoryFor(exercise);
      _bridge.send({
        'type': 'loadExerciseModel',
        'url': 'https://cdn.flexanatomy.app/animations/${exercise.slug}.glb',
        'clip': exercise.slug.replaceAll('-', '_'),
        'category': category,
      });
    } catch (_) {
      // fall back to slug-based procedural category
      _bridge.send({
        'type': 'loadExerciseModel',
        'url': 'https://cdn.flexanatomy.app/animations/${widget.exerciseSlug}.glb',
        'category': _categoryForSlug(widget.exerciseSlug),
      });
    }
  }

  static String _categoryFor(Exercise e) {
    final slug = e.slug;
    return _categoryForSlug(slug);
  }

  static String _categoryForSlug(String slug) {
    final s = slug.toLowerCase();
    if (RegExp(r'curl|preacher').hasMatch(s)) return 'curl';
    if (RegExp(r'squat|lunge|leg-press|split').hasMatch(s)) return 'squat';
    if (RegExp(r'deadlift|rdl|hip-thrust|hinge').hasMatch(s)) return 'hinge';
    if (RegExp(r'pull-up|chin|row|pulldown|face-pull').hasMatch(s)) return 'pull';
    if (RegExp(r'raise|lateral|fly|rear-delt').hasMatch(s)) return 'raise';
    if (RegExp(r'crunch|plank|twist|bicycle|ab').hasMatch(s)) return 'core';
    return 'press';
  }

  void _attach() {
    if (_attached || _webViewController == null) return;
    _bridge.attach(_webViewController!);
    _attached = true;
  }

  void _send(String type, [Map<String, dynamic>? extra]) {
    _bridge.send({'type': type, ...?extra});
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(exerciseDetailProvider(widget.exerciseSlug));
    final text = Theme.of(context).textTheme;
    final playing = _state == 'playing';

    return Scaffold(
      appBar: AppBar(title: Text('3D Tutorial', style: text.titleLarge)),
      body: detail.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorState(message: '$e', onRetry: () =>
            ref.invalidate(exerciseDetailProvider(widget.exerciseSlug))),
        data: (exercise) => Column(
          children: [
            // -------------------------------------------------- 3D viewport --
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Builder(
                    builder: (context) {
                      WidgetsBinding.instance.addPostFrameCallback((_) => _attach());
                      return WebViewWidget(controller: _webViewController!);
                    },
                  ),
                  if (_loadingModel)
                    const ColoredBox(
                      color: AppColors.bg,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  // camera presets overlay
                  Positioned(
                    top: AppSpacing.md,
                    right: AppSpacing.md,
                    child: Column(
                      children: [
                        for (final preset in const ['front', 'side', 'three_quarter'])
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: OverlayIconButton(
                              icon: switch (preset) {
                                'front' => Icons.person_outline,
                                'side' => Icons.rotate_90_degrees_cw_outlined,
                                _ => Icons.threed_rotation,
                              },
                              tooltip: preset.replaceAll('_', ' '),
                              onTap: () => _send('setCameraPreset', {'preset': preset}),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ----------------------------------------------------- controls --
            Container(
              color: AppColors.surface,
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                children: [
                  Row(
                    children: [
                      Text(_formatTime(_time), style: text.bodySmall),
                      Expanded(
                        child: Slider(
                          value: _time.clamp(0, _duration),
                          max: _duration,
                          onChanged: (v) => setState(() => _time = v),
                        ),
                      ),
                      Text(_formatTime(_duration), style: text.bodySmall),
                    ],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      OverlayIconButton(
                        icon: Icons.replay,
                        tooltip: 'Replay',
                        onTap: () => _send('replayExercise'),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Material(
                        color: AppColors.primary,
                        shape: const CircleBorder(),
                        child: IconButton(
                          tooltip: playing ? 'Pause' : 'Play',
                          iconSize: 30,
                          color: Colors.white,
                          onPressed: () =>
                              _send(playing ? 'pauseExercise' : 'playExercise'),
                          icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      OverlayIconButton(
                        icon: Icons.speed,
                        tooltip: 'Playback speed',
                        onTap: () => _showSpeedSheet(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final speed in const [0.25, 0.5, 1.0, 1.5])
                        Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.sm),
                          child: AppChip(
                            label: speed == speed.roundToDouble()
                                ? '${speed}x'
                                : '${speed}x',
                            selected: (_speed - speed).abs() < 0.01,
                            onTap: () {
                              setState(() => _speed = speed);
                              _send('setSpeed', {'speed': speed});
                            },
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),

            // ------------------------------------------------------ content --
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(exercise.name, style: text.headlineSmall),
                        ),
                        if (exercise.isPremium)
                          const AppBadge(label: 'PREMIUM', color: AppColors.warning),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.sm,
                      children: [
                        for (final m in exercise.primaryMuscles)
                          AppChip(label: m.name, selected: true),
                        for (final m in exercise.secondaryMuscles.take(3))
                          AppChip(label: m.name),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    if (exercise.tutorial != null) ...[
                      _Section(title: 'Starting position', body: exercise.tutorial!.startingPosition),
                      _Section(title: 'Breathing', body: exercise.tutorial!.breathing),
                      if (exercise.tutorial!.postureGuidance != null)
                        _Section(
                            title: 'Posture', body: exercise.tutorial!.postureGuidance!),
                    ],
                    if (exercise.steps.isNotEmpty) ...[
                      Text('Steps', style: text.titleMedium),
                      const SizedBox(height: AppSpacing.sm),
                      for (final step in exercise.steps)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CircleAvatar(
                                radius: 11,
                                backgroundColor: AppColors.primary.withValues(alpha: 0.2),
                                child: Text('${step.stepNumber}',
                                    style: const TextStyle(
                                        fontSize: 12, color: AppColors.primary)),
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(child: Text(step.instruction, style: text.bodyMedium)),
                            ],
                          ),
                        ),
                    ],
                    if (exercise.tutorial != null) ...[
                      if (exercise.tutorial!.commonMistakes.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.lg),
                        Text('Common mistakes', style: text.titleMedium),
                        const SizedBox(height: AppSpacing.sm),
                        for (final m in exercise.tutorial!.commonMistakes)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.close,
                                    size: 16, color: AppColors.danger),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(child: Text(m, style: text.bodyMedium)),
                              ],
                            ),
                          ),
                      ],
                      const SizedBox(height: AppSpacing.lg),
                      _Section(title: 'Safety', body: exercise.tutorial!.safetyNotes),
                    ],
                    const SizedBox(height: AppSpacing.xl),
                    AppCard(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _MiniStat(label: 'Sets', value: '${exercise.recommendedSets}'),
                          _MiniStat(label: 'Reps', value: '${exercise.recommendedReps}'),
                          _MiniStat(label: 'Rest', value: '${exercise.restSeconds}s'),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    SizedBox(
                      width: double.infinity,
                      child: AppButton(
                        label: 'Start this exercise',
                        icon: Icons.play_arrow,
                        onPressed: () => context.go('/library'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showSpeedSheet(BuildContext context) async {
    final speed = await showModalBottomSheet<double>(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: Text('Playback speed', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
            for (final s in const [0.25, 0.5, 0.75, 1.0, 1.5, 2.0])
              ListTile(
                title: Text(s == 1.0 ? 'Normal (1x)' : '${s}x${s < 1 ? ' — slow motion' : ''}'),
                trailing: (_speed - s).abs() < 0.01
                    ? const Icon(Icons.check, color: AppColors.accent)
                    : null,
                onTap: () => Navigator.pop(sheetContext, s),
              ),
          ],
        ),
      ),
    );
    if (speed != null) {
      setState(() => _speed = speed);
      _send('setSpeed', {'speed': speed});
    }
  }

  static String _formatTime(double seconds) {
    final s = seconds.floor();
    final m = s ~/ 60;
    return '$m:${(s % 60).toString().padLeft(2, '0')}';
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: text.labelLarge?.copyWith(color: AppColors.primary)),
          const SizedBox(height: 2),
          Text(body, style: text.bodyMedium),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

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
