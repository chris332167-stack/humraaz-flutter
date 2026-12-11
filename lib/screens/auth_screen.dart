import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase_config.dart';
import '../core/theme.dart';
import '../services/humraaz_backend.dart';
import '../widgets/brand_logo.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final fullName = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  bool signup = false, busy = false, showPassword = false, restoringSession = false;
  String? errorMessage;
  Future<void> Function()? retryAction;

  @override
  void initState() {
    super.initState();
    final client = supabaseClient;
    restoringSession = humraazBackend.hasRestoredSession || client?.auth.currentSession != null || client?.auth.currentUser != null;
    if (restoringSession) _restoreSavedSession();
  }

  Future<void> _restoreSavedSession() async {
    final client = supabaseClient;
    if (client?.auth.currentSession == null && client?.auth.currentUser == null && !humraazBackend.hasRestoredSession) {
      if (mounted) setState(() => restoringSession = false);
      return;
    }
    try {
      final profile = await humraazBackend.loadOwnProfile().timeout(const Duration(seconds: 3));
      if (mounted) context.go(profile == null ? '/onboarding' : '/home');
    } catch (_) {
      if (mounted) context.go('/home');
    }
  }

  @override
  void dispose() {
    fullName.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  String? _validateName(String? value) {
    if (!signup) return null;
    if (value == null || value.trim().isEmpty) return 'Enter your full name.';
    if (value.trim().length < 2) return 'Enter at least two characters.';
    return null;
  }

  String? _validateEmail(String? value) {
    final input = value?.trim() ?? '';
    if (input.isEmpty) return 'Enter your email address.';
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(input)) return 'Enter a valid email address.';
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.length < 6) return 'Password must be at least 6 characters.';
    return null;
  }

  Future<void> submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final client = supabaseClient;
    if (client == null) {
      setState(() { errorMessage = 'Humraaz is offline. Check your connection and retry, or use Preview experience.'; retryAction = submit; });
      return;
    }
    setState(() { busy = true; errorMessage = null; retryAction = null; });
    try {
      if (signup) {
        final response = await client.auth.signUp(
          email: email.text.trim(),
          password: password.text,
          data: {'full_name': fullName.text.trim(), 'display_name': fullName.text.trim()},
        );
        if (response.session == null) {
          await client.auth.signInWithPassword(email: email.text.trim(), password: password.text);
        }
        if (!mounted) return;
        context.go('/onboarding');
      } else {
        await client.auth.signInWithPassword(email: email.text.trim(), password: password.text);
        try {
          final profile = await humraazBackend.loadOwnProfile().timeout(const Duration(seconds: 3));
          if (mounted) context.go(profile == null ? '/onboarding' : '/home');
        } catch (_) {
          if (mounted) context.go('/home');
        }
      }
    } catch (error) {
      if (mounted) setState(() { errorMessage = _friendlyError(error); retryAction = submit; });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String _friendlyError(Object error) {
    final details = error is AuthException ? error.message : error.toString();
    final normalized = details.toLowerCase();
    if (normalized.contains('socketexception') || normalized.contains('failed host lookup') || normalized.contains('errno = 7') || normalized.contains('network is unreachable') || normalized.contains('connection refused')) {
      return 'Could not connect to Humraaz. Check your internet or DNS connection, then tap Retry.';
    }
    if (normalized.contains('invalid login credentials')) return 'Email or password is incorrect. Check both and try again.';
    if (normalized.contains('user already registered')) return 'An account already exists for this email. Choose Sign In to continue.';
    if (normalized.contains('email not confirmed')) return 'Your account was created, but Supabase rejected immediate sign-in. The project must allow sign-in without email confirmation; please retry after its settings are updated.';
    return details.trim().isEmpty ? 'Authentication failed. Please try again.' : details.trim();
  }

  Future<void> resetPassword() async {
    if (_validateEmail(email.text) != null) {
      setState(() => errorMessage = 'Enter a valid email address before requesting a password reset.');
      return;
    }
    final client = supabaseClient;
    if (client == null) {
      setState(() { errorMessage = 'Password reset is unavailable offline. Reconnect and retry.'; retryAction = resetPassword; });
      return;
    }
    setState(() { busy = true; errorMessage = null; retryAction = null; });
    try {
      await client.auth.resetPasswordForEmail(email.text.trim());
      if (mounted) {
        setState(() { errorMessage = null; retryAction = null; });
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('If an account exists for this email, a password reset link has been sent.')));
      }
    } catch (error) {
      if (mounted) setState(() { errorMessage = _friendlyError(error); retryAction = resetPassword; });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _setMode(bool value) {
    if (signup == value) return;
    setState(() { signup = value; errorMessage = null; retryAction = null; });
    _formKey.currentState?.reset();
  }

  @override
  Widget build(BuildContext context) => restoringSession
      ? const Scaffold(body: Center(child: CircularProgressIndicator()))
      : Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 470),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Center(child: BrandLogo(width: 220, height: 66)),
                  const SizedBox(height: 22),
                  const Center(child: Text('A sincere connection,\nrooted in what matters.', textAlign: TextAlign.center, style: TextStyle(fontSize: 30, height: 1.17, fontWeight: FontWeight.w800, letterSpacing: -.7))),
                  const SizedBox(height: 15),
                  Center(child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                    decoration: BoxDecoration(color: Palette.sage, borderRadius: BorderRadius.circular(24)),
                    child: const Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.verified_user_outlined, color: Palette.emerald, size: 17),
                      SizedBox(width: 7),
                      Text('Private & Verified Muslim Matrimony', style: TextStyle(color: Palette.emerald, fontSize: 12, fontWeight: FontWeight.w700)),
                    ]),
                  )),
                  const SizedBox(height: 24),
                  Card(
                    elevation: 5,
                    shadowColor: Palette.emerald.withValues(alpha: .12),
                    color: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(color: Palette.sage.withValues(alpha: .65), borderRadius: BorderRadius.circular(16)),
                          child: Row(children: [
                            _ModeButton(label: 'Sign In', selected: !signup, onTap: () => _setMode(false)),
                            _ModeButton(label: 'Create Account', selected: signup, onTap: () => _setMode(true)),
                          ]),
                        ),
                        const SizedBox(height: 20),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: Text(signup ? 'Create your private account' : 'Welcome back', key: ValueKey(signup), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                        ),
                        const SizedBox(height: 5),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: Text(
                            signup ? 'Begin a private, intentional introduction.' : 'Sign in to continue your Humraaz journey.',
                            key: ValueKey('subtitle-$signup'),
                            style: const TextStyle(fontSize: 13, color: Palette.muted),
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (errorMessage != null) ...[
                          _AuthErrorBanner(message: errorMessage!, busy: busy, onRetry: retryAction ?? submit, onDismiss: () => setState(() { errorMessage = null; retryAction = null; })),
                          const SizedBox(height: 14),
                        ],
                        Form(
                          key: _formKey,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          child: Column(children: [
                            AnimatedSize(
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOut,
                              child: signup
                                  ? Padding(
                                      padding: const EdgeInsets.only(bottom: 12),
                                      child: TextFormField(
                                        controller: fullName,
                                        textCapitalization: TextCapitalization.words,
                                        autofillHints: const [AutofillHints.name],
                                        validator: _validateName,
                                        decoration: const InputDecoration(labelText: 'Full name', prefixIcon: Icon(Icons.person_outline)),
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                            TextFormField(
                              controller: email,
                              keyboardType: TextInputType.emailAddress,
                              autofillHints: const [AutofillHints.email],
                              validator: _validateEmail,
                              decoration: const InputDecoration(labelText: 'Email address', prefixIcon: Icon(Icons.mail_outline)),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: password,
                              obscureText: !showPassword,
                              autofillHints: [signup ? AutofillHints.newPassword : AutofillHints.password],
                              validator: _validatePassword,
                              onFieldSubmitted: (_) { if (!busy) submit(); },
                              decoration: InputDecoration(
                                labelText: 'Password',
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  tooltip: showPassword ? 'Hide password' : 'Show password',
                                  onPressed: () => setState(() => showPassword = !showPassword),
                                  icon: Icon(showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                                ),
                              ),
                            ),
                          ]),
                        ),
                        if (!signup) Align(alignment: Alignment.centerRight, child: TextButton(onPressed: busy ? null : resetPassword, child: const Text('Forgot password?'))),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 54,
                          child: FilledButton(
                            onPressed: busy ? null : submit,
                            style: FilledButton.styleFrom(backgroundColor: Palette.emerald, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                            child: busy
                                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : Text(signup ? 'Create account' : 'Sign in', style: const TextStyle(fontWeight: FontWeight.w700)),
                          ),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 50,
                          child: OutlinedButton(
                            onPressed: busy ? null : () => context.go('/home'),
                            style: OutlinedButton.styleFrom(foregroundColor: Palette.emerald, side: const BorderSide(color: Palette.emerald), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                            child: const Text('Preview experience'),
                          ),
                        ),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text('Meet with intention. Build a future with trust.', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: Palette.muted)),
                ]),
              ),
            ),
          ),
        ),
      );
}

class _ModeButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _ModeButton({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Expanded(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(color: selected ? Palette.emerald : Colors.transparent, borderRadius: BorderRadius.circular(12)),
          child: TextButton(
            onPressed: onTap,
            style: TextButton.styleFrom(foregroundColor: selected ? Colors.white : Palette.muted, minimumSize: const Size(0, 44)),
            child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700))),
          ),
        ),
      );
}

class _AuthErrorBanner extends StatelessWidget {
  final String message;
  final bool busy;
  final VoidCallback onRetry, onDismiss;
  const _AuthErrorBanner({required this.message, required this.busy, required this.onRetry, required this.onDismiss});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(13, 12, 8, 10),
        decoration: BoxDecoration(color: const Color(0xFFFFE8E6), border: Border.all(color: const Color(0xFFB3261E)), borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.error_outline, color: Color(0xFF8C1D18), size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(message, style: const TextStyle(color: Color(0xFF641B16), fontWeight: FontWeight.w600, fontSize: 13))),
            IconButton(tooltip: 'Dismiss', visualDensity: VisualDensity.compact, onPressed: onDismiss, icon: const Icon(Icons.close, size: 18, color: Color(0xFF641B16))),
          ]),
          Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: busy ? null : onRetry, icon: const Icon(Icons.refresh, size: 17), label: const Text('Retry'), style: TextButton.styleFrom(foregroundColor: const Color(0xFF641B16), visualDensity: VisualDensity.compact))),
        ]),
      );
}
