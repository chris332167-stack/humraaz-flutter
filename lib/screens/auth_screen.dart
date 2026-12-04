import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/supabase_config.dart';
import '../core/theme.dart';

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
    if (supabaseClient == null) { context.go('/onboarding'); return; }
    setState(() => busy = true);
    try {
      if (signup) {
        await supabaseClient!.auth.signUp(email: email.text.trim(), password: password.text);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Check your email to confirm your account.')));
      } else {
        await supabaseClient!.auth.signInWithPassword(email: email.text.trim(), password: password.text);
        if (mounted) context.go('/home');
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not sign in: $error')));
    } finally { if (mounted) setState(() => busy = false); }
  }
  @override Widget build(BuildContext context) => Scaffold(body: SafeArea(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(28, 30, 28, 24), child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Container(width: 54, height: 54, decoration: BoxDecoration(color: Palette.emerald, borderRadius: BorderRadius.circular(18)), child: const Icon(Icons.nightlight_round, color: Palette.gold, size: 28)),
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
