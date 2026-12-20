import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../app/theme/app_theme.dart';
import '../../data/dto/anatomy_models.dart';
import '../../data/repositories/content_repository.dart';
import '../../data/dto/exercise_models.dart';
import '../../design/states.dart';
import '../../design/widgets.dart';
import 'anatomy_bridge.dart';
import 'anatomy_controller.dart';

/// Primary feature: interactive 3D anatomy explorer (Workflow A).
///
/// Layout: full-bleed WebView + overlay controls (view switch, reset camera,
/// multi-select, search) + muscle detail bottom sheet with related exercises.
class AnatomyScreen extends ConsumerStatefulWidget {
  const AnatomyScreen({super.key});

  @override
  ConsumerState<AnatomyScreen> createState() => _AnatomyScreenState();
}

class _AnatomyScreenState extends ConsumerState<AnatomyScreen> {
  late final AnatomyBridge _bridge;
  WebViewController? _webViewController;
  bool _bridgeAttached = false;
  bool _webviewLoading = true;

  @override
  void initState() {
    super.initState();
    _bridge = AnatomyBridge();
    _createWebViewController();
  }

  void _createWebViewController() {
    _webViewController = AnatomyBridge.createController(
      onEvent: (event) {
        ref.read(anatomyControllerProvider.notifier).handleEvent(event);
        if (event is BridgeReadyEvent) {
          _bridge.markReady();
          setState(() => _webviewLoading = false);
        }
        if (event is FallbackEvent || event is BridgeErrorEvent) {
          setState(() => _webviewLoading = false);
        }
      },
    );
    _webViewController!.loadFlutterAsset('assets/web/anatomy/index.html');
  }

  void _attachBridge() {
    if (_bridgeAttached || _webViewController == null) return;
    _bridge.attach(_webViewController!);
    ref.read(anatomyControllerProvider.notifier).attachBridge(_bridge);
    _bridgeAttached = true;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(anatomyControllerProvider);
    final catalog = ref.watch(anatomyCatalogProvider);

    return Scaffold(
      body: Stack(
        children: [
          // ------------------------------------------------------ 3D canvas --
          Positioned.fill(
            child: catalog.when(
              loading: () => const ColoredBox(
                color: AppColors.bg,
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => ErrorState(
                message: '$e',
                onRetry: () => ref.invalidate(anatomyCatalogProvider),
              ),
              data: (_) {
                // attach the bridge once the controller exists
                WidgetsBinding.instance.addPostFrameCallback((_) => _attachBridge());
                if (state.fallbackMode) return _FallbackAtlas(bridge: _bridge);
                return WebViewWidget(controller: _webViewController!);
              },
            ),
          ),

          // -------------------------------------------------------- overlays --
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                children: [
                  _TopOverlay(state: state, controller: ref.read(anatomyControllerProvider.notifier)),
                  const Spacer(),
                  if (!state.fallbackMode)
                    Align(
                      alignment: Alignment.bottomRight,
                      child: OverlayIconButton(
                        icon: Icons.center_focus_strong,
                        tooltip: 'Reset camera',
                        onTap: () => ref.read(anatomyControllerProvider.notifier).resetCamera(),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // --------------------------------------------------- loading veil --
          if (_webviewLoading && !state.fallbackMode)
            const ColoredBox(
              color: AppColors.bg,
              child: Center(child: CircularProgressIndicator()),
            ),

          // -------------------------------------------------- muscle sheet --
          if (state.activeMuscle != null)
            _MuscleSheet(
              muscle: state.activeMuscle!,
              exercises: state.muscleExercises,
              loading: state.exercisesLoading,
              multiSelect: state.multiSelect,
              onClose: () => ref.read(anatomyControllerProvider.notifier).closeSheet(),
            ),

          if (state.error != null)
            Positioned(
              left: 16,
              right: 16,
              bottom: 96,
              child: Material(
                color: AppColors.danger.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(state.error!, style: const TextStyle(color: Colors.white)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TopOverlay extends ConsumerWidget {
  const _TopOverlay({required this.state, required this.controller});

  final AnatomyState state;
  final AnatomyController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      children: [
        // search + view switch row
        Row(
          children: [
            Expanded(
              child: _MuscleSearchField(
                onPick: (muscle) => controller.selectMuscle(muscle.id),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            OverlayIconButton(
              icon: state.multiSelect ? Icons.playlist_add_check : Icons.playlist_add,
              tooltip: 'Multi-select muscles',
              onTap: () => controller.setMultiSelect(!state.multiSelect),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            for (final view in const ['front', 'back', 'left', 'right'])
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
                child: AppChip(
                  label: view,
                  selected: state.view == view,
                  onTap: () => controller.setView(view),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _MuscleSearchField extends ConsumerStatefulWidget {
  const _MuscleSearchField({required this.onPick});

  final void Function(Muscle muscle) onPick;

  @override
  ConsumerState<_MuscleSearchField> createState() => _MuscleSearchFieldState();
}

class _MuscleSearchFieldState extends ConsumerState<_MuscleSearchField> {
  final _controller = TextEditingController();
  List<Muscle> _results = const [];
  bool _showResults = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _search(String query) async {
    final results =
        await ref.read(anatomyControllerProvider.notifier).searchMuscles(query);
    if (mounted) setState(() => _results = results);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextField(
          controller: _controller,
          onChanged: (v) {
            setState(() => _showResults = v.trim().isNotEmpty);
            _search(v);
          },
          style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
          decoration: InputDecoration(
            hintText: 'Search muscles…',
            isDense: true,
            prefixIcon: const Icon(Icons.search, size: 20),
            suffixIcon: _showResults
                ? IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () {
                      _controller.clear();
                      setState(() {
                        _results = const [];
                        _showResults = false;
                      });
                    },
                  )
                : null,
          ),
        ),
        if (_showResults && _results.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: AppSpacing.xs),
            constraints: const BoxConstraints(maxHeight: 220),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: AppColors.border),
            ),
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              children: [
                for (final muscle in _results)
                  ListTile(
                    dense: true,
                    title: Text(muscle.name, style: const TextStyle(fontSize: 14)),
                    subtitle: Text(muscle.groupName,
                        style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                    onTap: () {
                      widget.onPick(muscle);
                      _controller.clear();
                      setState(() {
                        _results = const [];
                        _showResults = false;
                      });
                    },
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Non-3D fallback: searchable muscle atlas (PRD performance requirement).
class _FallbackAtlas extends ConsumerWidget {
  const _FallbackAtlas({required this.bridge});

  final AnatomyBridge bridge;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final muscles = ref.watch(allMusclesProvider);
    final catalog = ref.watch(anatomyCatalogProvider);

    if (catalog.isLoading) return const Center(child: CircularProgressIndicator());
    if (catalog.hasError) {
      return ErrorState(
        message: '${catalog.error}',
        onRetry: () => ref.invalidate(anatomyCatalogProvider),
      );
    }

    final grouped = <String, List<Muscle>>{};
    for (final m in muscles) {
      (grouped[m.groupName] ??= []).add(m);
    }

    return ColoredBox(
      color: AppColors.bg,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 72, AppSpacing.lg, AppSpacing.lg),
        children: [
          const AppBadge(label: '2D fallback — 3D unavailable', color: AppColors.warning),
          const SizedBox(height: AppSpacing.md),
          for (final entry in grouped.entries) ...[
            Text(entry.key,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(color: AppColors.textSecondary)),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final m in entry.value)
                  AppChip(
                    label: m.name,
                    onTap: () =>
                        ref.read(anatomyControllerProvider.notifier).selectMuscle(m.id),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
        ],
      ),
    );
  }
}

/// Bottom sheet with muscle info + exercises targeting it (Workflow A).
class _MuscleSheet extends ConsumerWidget {
  const _MuscleSheet({
    required this.muscle,
    required this.exercises,
    required this.loading,
    required this.multiSelect,
    required this.onClose,
  });

  final Muscle muscle;
  final List<Exercise> exercises;
  final bool loading;
  final bool multiSelect;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;

    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        constraints: const BoxConstraints(maxHeight: 420),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(muscle.name, style: text.headlineSmall),
                        Text(muscle.groupName,
                            style: text.bodySmall?.copyWith(color: AppColors.accent)),
                      ],
                    ),
                  ),
                  if (multiSelect)
                    const AppBadge(label: 'multi-select', color: AppColors.warning),
                  const SizedBox(width: AppSpacing.sm),
                  OverlayIconButton(icon: Icons.close, onTap: onClose),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(muscle.description, style: text.bodyMedium),
              if (muscle.functionText != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text('Function: ${muscle.functionText}', style: text.bodySmall),
              ],
              const SizedBox(height: AppSpacing.xl),
              Text('Exercises', style: text.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              if (loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (exercises.isEmpty)
                const EmptyState(
                  icon: Icons.fitness_center_outlined,
                  title: 'No exercises mapped yet',
                  message: 'Content for this muscle is coming soon.',
                )
              else
                for (final ex in exercises)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: AppCard(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                      onTap: () => context.push('/library/exercise/${ex.slug}'),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(ex.name, style: text.titleMedium),
                                const SizedBox(height: 2),
                                Text(
                                  '${ex.targetsPrimary ? 'Primary' : 'Secondary'} · '
                                  '${ex.difficulty}',
                                  style: text.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          if (ex.isPremium)
                            const AppBadge(label: 'PRO', color: AppColors.warning),
                          const Icon(Icons.chevron_right, color: AppColors.textMuted),
                        ],
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
