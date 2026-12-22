import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../core/errors.dart';
import '../../data/repositories/auth_repository.dart';
import '../../design/widgets.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.next});

  final String? next;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _loading = false;
  bool _obscure = true;
  String? _error;
  String? _fieldError;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _error = null;
      _fieldError = null;
    });
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _loading = true);
    try {
      await ref.read(authRepositoryProvider).login(
            email: _email.text,
            password: _password.text,
          );
      _goNext();
    } on AuthException catch (e) {
      setState(() {
        if (e.code == 'email_unconfirmed') {
          _error = e.message;
        } else if (e.code == 'invalid_credentials') {
          _fieldError = e.message;
        } else {
          _error = e.message;
        }
      });
    } on AppException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _oauth(ProviderType type) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(authRepositoryProvider);
      type == ProviderType.google ? await repo.signInWithGoogle() : await repo.signInWithApple();
      // OAuth completes via deep link → auth stream drives navigation
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _goNext() {
    final next = widget.next;
    if (next != null && next.isNotEmpty && next != '/login') {
      context.go(next);
    } else {
      context.go('/home');
    }
  }

  Future<void> _continueAsGuest() async {
    ref.read(guestModeProvider.notifier).enable();
    context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Sign in')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Welcome back', style: text.displayMedium?.copyWith(fontFamily: AppFonts.display)),
                const SizedBox(height: AppSpacing.xs),
                Text('Sign in to continue training.', style: text.bodySmall),
                const SizedBox(height: AppSpacing.xl),
                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Text(_error!, style: const TextStyle(color: AppColors.danger, fontSize: 14)),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
                AppTextField(
                  label: 'Email',
                  controller: _email,
                  hint: 'you@example.com',
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  prefixIcon: Icons.mail_outline,
                  errorText: _fieldError,
                  onChanged: (_) => setState(() => _fieldError = null),
                  // Client-side gate: a malformed email must never reach the
                  // network layer (server re-validates as defense in depth).
                  validator: (v) {
                    final t = (v ?? '').trim();
                    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t)) {
                      return 'Enter a valid email address';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.lg),
                AppTextField(
                  label: 'Password',
                  controller: _password,
                  obscure: _obscure,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.password],
                  prefixIcon: Icons.lock_outline,
                  onSubmitted: (_) => _submit(),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _loading ? null : () => context.push('/forgot'),
                    child: const Text('Forgot password?'),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppButton(label: 'Sign in', loading: _loading, onPressed: _submit),
                const SizedBox(height: AppSpacing.xl),
                Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                      child: Text('or continue with', style: text.bodySmall),
                    ),
                    const Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: AppSpacing.xl),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _loading ? null : () => _oauth(ProviderType.google),
                        icon: const Icon(Icons.g_mobiledata, size: 26),
                        label: const Text('Google'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _loading ? null : () => _oauth(ProviderType.apple),
                        icon: const Icon(Icons.apple, size: 22),
                        label: const Text('Apple'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xl),
                AppButton(
                  label: 'Browse as guest',
                  variant: AppButtonVariant.ghost,
                  onPressed: _loading ? null : _continueAsGuest,
                ),
                const SizedBox(height: AppSpacing.lg),
                // Wrap (not Row): the prompt + button overflow 360dp screens.
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  runSpacing: AppSpacing.xs,
                  children: [
                    Text("Don't have an account?", style: text.bodySmall),
                    TextButton(
                      onPressed: _loading ? null : () => context.push('/register'),
                      child: const Text('Sign up'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum ProviderType { google, apple }
