import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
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
  final email = TextEditingController();
  final password = TextEditingController();
  bool signup = false, busy = false, showPassword = false;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (email.text.trim().isEmpty || password.text.length < 6) {
      _showError('Enter your email and a password with at least 6 characters.');
      return;
    }
    final client = supabaseClient;
    if (client == null) {
      _showError('Connection to Humraaz is unavailable. Check your internet connection and try again.');
      return;
    }
    setState(() => busy = true);
    try {
      if (signup) {
        final response = await client.auth.signUp(email: email.text.trim(), password: password.text);
        if (!mounted) return;
        if (response.session != null) {
          context.go('/onboarding');
        } else {
          _showInfo('Account created. Check your email to confirm it, then sign in.');
        }
      } else {
        await client.auth.signInWithPassword(email: email.text.trim(), password: password.text);
        final profile = await humraazBackend.loadOwnProfile();
        if (mounted) context.go(profile == null ? '/onboarding' : '/home');
      }
    } catch (error) {
      if (mounted) _showError(_friendlyError(error), onRetry: submit);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String _friendlyError(Object error) {
    final details = error.toString().toLowerCase();
    if (details.contains('socketexception') || details.contains('failed host lookup') || details.contains('errno = 7') || details.contains('network is unreachable')) {
      return 'Humraaz could not reach the server. Check your internet or DNS connection, then retry.';
    }
    if (details.contains('invalid login credentials')) return 'That email and password do not match. Check them and try again.';
    if (details.contains('user already registered')) return 'An account already exists for this email. Switch to Log in instead.';
    if (details.contains('email not confirmed')) return 'Please confirm your email using the link we sent, then try again.';
    return signup ? 'We could not create your account. Check your details and try again.' : 'We could not sign you in. Check your details and try again.';
  }

  void _showError(String message, {Future<void> Function()? onRetry}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), action: SnackBarAction(label: 'Retry', onPressed: () { (onRetry ?? submit)(); })));
  }

  void _showInfo(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> resetPassword() async {
    if (email.text.trim().isEmpty) {
      _showError('Enter your email address first, then choose Forgot password.');
      return;
    }
    final client = supabaseClient;
    if (client == null) {
      _showError('Password reset is unavailable offline. Reconnect and try again.');
      return;
    }
    setState(() => busy = true);
    try {
      await client.auth.resetPasswordForEmail(email.text.trim());
      if (mounted) _showInfo('If an account exists for this email, a password reset link is on its way.');
    } catch (error) {
      if (mounted) _showError(_friendlyError(error), onRetry: resetPassword);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(28, 30, 28, 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const BrandLogo(width: 220, height: 66),
                  const SizedBox(height: 32),
                  const Text('A sincere connection,\nrooted in what matters.', style: TextStyle(fontSize: 34, height: 1.18, fontWeight: FontWeight.w800, letterSpacing: -1.1)),
                  const SizedBox(height: 12),
                  const Text('Meet with intention. Build a future with trust.', style: TextStyle(fontSize: 15, color: Palette.muted)),
                  const SizedBox(height: 34),
                  TextField(controller: email, keyboardType: TextInputType.emailAddress, autofillHints: const [AutofillHints.email], decoration: const InputDecoration(labelText: 'Email address', prefixIcon: Icon(Icons.mail_outline))),
                  const SizedBox(height: 12),
                  TextField(
                    controller: password,
                    obscureText: !showPassword,
                    autofillHints: [signup ? AutofillHints.newPassword : AutofillHints.password],
                    onSubmitted: (_) => busy ? null : submit(),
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
                  Align(
                    alignment: Alignment.centerRight,
                    child: signup
                        ? TextButton(onPressed: () => setState(() => signup = false), child: const Text('Already have an account? Log in'))
                        : Wrap(alignment: WrapAlignment.end, children: [
                            TextButton(onPressed: busy ? null : resetPassword, child: const Text('Forgot password?')),
                            TextButton(onPressed: () => setState(() => signup = true), child: const Text('New to Humraaz? Create an account')),
                          ]),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton(
                      onPressed: busy ? null : submit,
                      style: FilledButton.styleFrom(backgroundColor: Palette.emerald, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                      child: busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Text(signup ? 'Create account' : 'Continue with email'),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: OutlinedButton(
                      onPressed: busy ? null : () => context.go('/home'),
                      style: OutlinedButton.styleFrom(foregroundColor: Palette.emerald, side: const BorderSide(color: Palette.emerald), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                      child: const Text('Preview experience'),
                    ),
                  ),
                  const SizedBox(height: 25),
                  const Center(child: Text('A considered space for Muslim marriage', style: TextStyle(color: Palette.muted, fontSize: 12))),
                ]),
              ),
            ),
          ),
        ),
      );
}
