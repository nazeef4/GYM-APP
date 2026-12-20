import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../../app/theme/app_theme.dart';
import '../../core/analytics.dart';
import '../../core/errors.dart';
import '../../data/repositories/subscription_repository.dart';
import '../../design/states.dart';
import '../../design/widgets.dart';

/// Subscription paywall: offerings, purchase, restore, renewal disclosure.
/// All entitlement decisions are server-verified (Workflow E).
class PaywallScreen extends ConsumerStatefulWidget {
  const PaywallScreen({super.key, this.reason});

  final String? reason;

  @override
  ConsumerState<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends ConsumerState<PaywallScreen> {
  Map<String, Package> _packages = {};
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String _selected = '';

  static const _features = [
    ('Complete exercise library', Icons.menu_book_outlined),
    ('All 3D exercise animations', Icons.threed_rotation),
    ('Slow-motion playback & camera controls', Icons.slow_motion_video),
    ('Unlimited workout plans', Icons.playlist_add_check),
    ('Advanced progress analytics', Icons.insights_outlined),
    ('Detailed muscle training history', Icons.accessibility_new),
    ('Offline exercise downloads', Icons.download_outlined),
    ('Premium training programs', Icons.workspace_premium_outlined),
  ];

  @override
  void initState() {
    super.initState();
    Analytics.capture('subscription_viewed', properties: {'reason': widget.reason ?? 'unknown'});
    _load();
  }

  Future<void> _load() async {
    try {
      final offerings =
          await ref.read(subscriptionRepositoryProvider).fetchOfferings();
      if (!mounted) return;
      setState(() {
        _packages = offerings;
        // prefer annual when present (best value), else first package
        _selected = offerings.keys.firstWhere(
          (k) => k.toLowerCase().contains('annual') || k.toLowerCase().contains('year'),
          orElse: () => offerings.keys.first,
        );
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is AppException ? e.message : '$e';
        _loading = false;
      });
    }
  }

  Future<void> _purchase() async {
    final package = _packages[_selected];
    if (package == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final unlocked =
          await ref.read(subscriptionStatusProvider.notifier).purchase(package);
      if (!mounted) return;
      if (unlocked) {
        Analytics.capture('subscription_purchased',
            properties: {'package': _selected});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Premium unlocked — enjoy!')),
        );
        Navigator.of(context).pop(true);
      } else {
        setState(() => _error = 'Purchase was cancelled.');
      }
    } on AppException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final restored =
          await ref.read(subscriptionStatusProvider.notifier).restore();
      if (!mounted) return;
      if (restored) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Purchase restored.')),
        );
        Navigator.of(context).pop(true);
      } else {
        setState(() => _error = 'No previous purchases found.');
      }
    } on AppException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('FlexAnatomy Premium'),
        actions: [
          TextButton(onPressed: _busy ? null : _restore, child: const Text('Restore')),
        ],
      ),
      body: _loading
          ? const SkeletonList()
          : _error != null && _packages.isEmpty
              ? ErrorState(message: _error!, onRetry: _load)
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppColors.primary.withValues(alpha: 0.25),
                              AppColors.accent.withValues(alpha: 0.15),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                        ),
                        child: Column(
                          children: [
                            const Icon(Icons.workspace_premium,
                                size: 44, color: AppColors.warning),
                            const SizedBox(height: AppSpacing.sm),
                            Text('Unlock your full potential',
                                style: text.headlineSmall?.copyWith(
                                    fontFamily: AppFonts.display)),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              widget.reason == 'tutorial'
                                  ? '3D tutorials with slow motion are Premium.'
                                  : 'Everything you need to train with precision.',
                              style: text.bodySmall,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      for (final (feature, icon) in _features)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: Row(
                            children: [
                              Icon(icon, size: 20, color: AppColors.accent),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(child: Text(feature, style: text.bodyMedium)),
                            ],
                          ),
                        ),
                      const SizedBox(height: AppSpacing.xl),

                      // ---- plan picker ----
                      for (final entry in _packages.entries)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: AppCard(
                            selected: _selected == entry.key,
                            onTap: () => setState(() => _selected = entry.key),
                            child: Row(
                              children: [
                                Icon(
                                  _selected == entry.key
                                      ? Icons.radio_button_checked
                                      : Icons.radio_button_off,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(_labelFor(entry.key),
                                          style: text.titleMedium),
                                      Text(
                                        entry.value.storeProduct.title,
                                        style: text.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  entry.value.storeProduct.priceString,
                                  style: text.titleLarge
                                      ?.copyWith(fontFamily: AppFonts.display),
                                ),
                              ],
                            ),
                          ),
                        ),

                      if (_error != null) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Text(_error!,
                            style: const TextStyle(color: AppColors.danger, fontSize: 13),
                            textAlign: TextAlign.center),
                      ],
                      const SizedBox(height: AppSpacing.lg),
                      AppButton(
                        label: 'Continue',
                        loading: _busy,
                        onPressed: _packages.isEmpty ? null : _purchase,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        'Subscriptions are billed through the App Store / Google Play. '
                        'Payment is charged to your store account at confirmation. '
                        'Subscriptions auto-renew unless cancelled at least 24 hours '
                        'before the end of the current period; manage or cancel any '
                        'time in your store account settings. A free trial, if offered, '
                        'forfeits when you purchase a subscription. Premium features '
                        'unlock after server-side purchase verification.',
                        style: text.bodySmall?.copyWith(fontSize: 11),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          TextButton(
                            onPressed: () {},
                            child: const Text('Terms of Service'),
                          ),
                          TextButton(
                            onPressed: () {},
                            child: const Text('Privacy Policy'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
    );
  }

  static String _labelFor(String key) {
    final k = key.toLowerCase();
    if (k.contains('annual') || k.contains('year')) return 'Annual — best value';
    if (k.contains('monthly') || k.contains('month')) return 'Monthly';
    if (k.contains('weekly')) return 'Weekly';
    return key;
  }
}
