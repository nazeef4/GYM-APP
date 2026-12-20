import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../core/errors.dart';
import '../../data/repositories/auth_repository.dart';
import '../../design/widgets.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _loading = false;
  bool _obscure = true;
  bool _consent = false;
  String? _error;
  bool _confirmationSent = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!_consent) {
      setState(() => _error = 'Please accept the Terms and Privacy Policy.');
      return;
    }
    setState(() => _loading = true);
    try {
      await ref.read(authRepositoryProvider).register(
            email: _email.text,
            password: _password.text,
            displayName: _name.text,
          );
      if (mounted) context.go('/onboarding');
    } on AuthException catch (e) {
      if (e.code == 'email_confirm_sent') {
        setState(() => _confirmationSent = true);
      } else {
        setState(() => _error = e.message);
      }
    } on AppException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resend() async {
    try {
      await ref.read(authRepositoryProvider).resendConfirmation(_email.text);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Confirmation email sent.')),
        );
      }
    } on AppException catch (e) {
      setState(() => _error = e.message);
    }
  }

  String? _validatePassword(String? value) {
    final v = value ?? '';
    if (v.length < 8) return 'At least 8 characters';
    if (v.length > 128) return 'Too long';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    if (_confirmationSent) {
      return Scaffold(
        appBar: AppBar(title: const Text('Confirm email')),
        body: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.mark_email_read_outlined, size: 56, color: AppColors.accent),
              const SizedBox(height: AppSpacing.lg),
              Text('Check your inbox', style: text.headlineSmall),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'We sent a confirmation link to ${_email.text}. '
                'Confirm your email, then sign in.',
                style: text.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.xl),
              AppButton(label: 'Back to sign in', onPressed: () => context.go('/login')),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: 'Resend email',
                variant: AppButtonVariant.secondary,
                onPressed: _resend,
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Create account')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Join FlexAnatomy', style: text.displayMedium?.copyWith(fontFamily: AppFonts.display)),
                const SizedBox(height: AppSpacing.xs),
                Text('Train smarter with 3D anatomy guidance.', style: text.bodySmall),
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
                  label: 'Display name',
                  controller: _name,
                  hint: 'How should we call you?',
                  autofillHints: const [AutofillHints.name],
                  prefixIcon: Icons.person_outline,
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Enter your name' : null,
                ),
                const SizedBox(height: AppSpacing.lg),
                AppTextField(
                  label: 'Email',
                  controller: _email,
                  hint: 'you@example.com',
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  prefixIcon: Icons.mail_outline,
                  validator: (v) {
                    final t = (v ?? '').trim();
                    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t)) {
                      return 'Enter a valid email';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.lg),
                AppTextField(
                  label: 'Password',
                  controller: _password,
                  obscure: _obscure,
                  autofillHints: const [AutofillHints.newPassword],
                  prefixIcon: Icons.lock_outline,
                  validator: _validatePassword,
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Checkbox(
                      value: _obscure,
                      onChanged: (v) => setState(() => _obscure = v ?? true),
                      visualDensity: VisualDensity.compact,
                    ),
                    const Text('Hide password', style: TextStyle(fontSize: 13)),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                CheckboxListTile(
                  value: _consent,
                  onChanged: (v) => setState(() => _consent = v ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'I agree to the Terms of Service and Privacy Policy, and consent to '
                    'processing of my training data as described.',
                    style: TextStyle(fontSize: 13),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppButton(label: 'Create account', loading: _loading, onPressed: _submit),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Already registered?', style: text.bodySmall),
                    TextButton(
                      onPressed: _loading ? null : () => context.go('/login'),
                      child: const Text('Sign in'),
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
