import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/supabase_config.dart';
import '../core/theme.dart';
import '../services/humraaz_backend.dart';
import '../widgets/brand_logo.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override State<AuthScreen> createState() => _AuthScreenState();
}
class _AuthScreenState extends State<AuthScreen> {
  final email = TextEditingController(), password = TextEditingController();
  bool signup = false, busy = false;
  @override void dispose() { email.dispose(); password.dispose(); super.dispose(); }
  Future<void> submit() async {
    if (email.text.trim().isEmpty || password.text.length < 6) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter your email and a password of at least 6 characters.'))); return; }
    final client = supabaseClient;
    if (client == null) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sign-in is unavailable. Configure the Supabase publishable key and try again, or choose Preview experience.'))); return; }
    setState(() => busy = true);
    try {
      if (signup) {
        final response = await client.auth.signUp(email: email.text.trim(), password: password.text);
        if (!mounted) return;
        if (response.session != null) {
          context.go('/onboarding');
        } else {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Check your email to confirm your account, then sign in to continue.')));
        }
      } else {
        await client.auth.signInWithPassword(email: email.text.trim(), password: password.text);
        final profile = await humraazBackend.loadOwnProfile();
        if (mounted) context.go(profile == null ? '/onboarding' : '/home');
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not sign in: $error')));
    } finally { if (mounted) setState(() => busy = false); }
  }
  @override Widget build(BuildContext context) => Scaffold(body: SafeArea(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(28, 30, 28, 24), child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    const BrandLogo(width: 220, height: 66),
    const SizedBox(height: 32), const Text('A sincere connection,\nrooted in what matters.', style: TextStyle(fontSize: 34, height: 1.18, fontWeight: FontWeight.w800, letterSpacing: -1.1)),
    const SizedBox(height: 12), const Text('Meet with intention. Build a future with trust.', style: TextStyle(fontSize: 15, color: Palette.muted)),
    const SizedBox(height: 34), TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email address', prefixIcon: Icon(Icons.mail_outline))),
    const SizedBox(height: 12), TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'Password', prefixIcon: Icon(Icons.lock_outline))),
    Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => setState(() => signup = !signup), child: Text(signup ? 'Already have an account? Log in' : 'New to Humraaz? Create an account', style: const TextStyle(color: Palette.emerald)))),
    const SizedBox(height: 8), SizedBox(width: double.infinity, height: 54, child: FilledButton(onPressed: busy ? null : submit, style: FilledButton.styleFrom(backgroundColor: Palette.emerald, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), child: busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Text(signup ? 'Create account' : 'Continue with email'))),
    const SizedBox(height: 14), SizedBox(width: double.infinity, height: 52, child: OutlinedButton(onPressed: () => context.go('/home'), style: OutlinedButton.styleFrom(foregroundColor: Palette.emerald, side: const BorderSide(color: Palette.emerald), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), child: const Text('Preview experience'))),
    const SizedBox(height: 25), const Center(child: Text('A considered space for Muslim marriage', style: TextStyle(color: Palette.muted, fontSize: 12))),
  ]))))));
}
