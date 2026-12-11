import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/supabase_config.dart';
import '../core/theme.dart';
import '../services/humraaz_backend.dart';

const adminEmail = 'contact@humraazapp.com';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool blur = true, paused = false, loading = true;
  final Set<String> savingSettings = {};
  Map<String, dynamic> profile = {};
  String? profileError;
  bool get isAdmin => supabaseClient?.auth.currentUser?.email?.toLowerCase() == adminEmail;
  String get planLabel {
    final plan = '${profile['plan'] ?? 'free'}';
    return plan.toLowerCase() == 'free' ? 'Basic' : plan.toUpperCase();
  }

  @override
  void initState() { super.initState(); _loadProfile(); }

  Future<void> _loadProfile() async {
    setState(() { loading = true; profileError = null; });
    try {
      final value = await humraazBackend.loadOwnProfile();
      if (!mounted) return;
      setState(() {
        profile = value ?? {};
        blur = profile['private_photos'] == true;
        paused = profile['paused'] == true;
      });
    } catch (error) {
      if (mounted) setState(() => profileError = humraazErrorMessage(error));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  int get completion {
    const keys = ['first_name', 'last_name', 'gender', 'date_of_birth', 'city', 'profession', 'bio', 'sect', 'education', 'marriage_timeline', 'gallery_paths'];
    final complete = keys.where((key) {
      final value = key == 'gallery_paths' ? profile[key] : profile[key];
      return value is List ? value.length >= 3 : value != null && value.toString().trim().isNotEmpty;
    }).length;
    return ((complete / keys.length) * 100).round();
  }

  Future<void> deleteAccount() async {
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: const Text('Delete your account?'), content: const Text('This permanently removes your account and profile. This action cannot be undone.'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep account')), TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Continue'))]));
    if (confirmed != true || !mounted) return;
    final finalConfirm = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: const Text('One last confirmation'), content: const Text('Are you certain you want to delete your Humraaz account?'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete account'))]));
    if (finalConfirm == true) {
      try {
        await humraazBackend.deleteOwnAccount();
        await supabaseClient?.auth.signOut();
        if (mounted) context.go('/');
      } catch (error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Account deletion failed: ${humraazErrorMessage(error)}'), action: SnackBarAction(label: 'Retry', onPressed: deleteAccount)));
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        children: [
          const Text('Your profile', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
          const Text('A little more about you goes a long way.', style: TextStyle(color: Palette.muted)),
          const SizedBox(height: 20),
          if (profileError != null) Card(color: const Color(0xFFFFE8E6), child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Could not load your profile: $profileError'), TextButton.icon(onPressed: _loadProfile, icon: const Icon(Icons.refresh), label: const Text('Retry'))]))),
          InkWell(
            borderRadius: BorderRadius.circular(21),
            onTap: () => context.push('/onboarding'),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: Palette.sage, borderRadius: BorderRadius.circular(21)),
              child: Row(children: [
                SizedBox(width: 70, height: 70, child: Stack(alignment: Alignment.center, children: [
                  CircularProgressIndicator(value: loading ? null : completion / 100, strokeWidth: 7, backgroundColor: Colors.white, color: Palette.emerald),
                  Text(loading ? '…' : '$completion%', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Palette.emerald)),
                ])),
                const SizedBox(width: 15),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Your story is taking shape', style: TextStyle(fontWeight: FontWeight.bold)),
                  Text(completion >= 100 ? 'Your profile is complete' : 'Complete your profile to reach 100%', style: const TextStyle(fontSize: 12, color: Palette.muted)),
                ])),
                const Icon(Icons.chevron_right),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          _Option(Icons.photo_library_outlined, 'Photos & verification', 'Manage your photos and selfie status', () => context.push('/onboarding')),
          _Option(Icons.workspace_premium_outlined, 'Your plan · $planLabel', 'Basic plan and membership options', _showPlan),
          if (isAdmin) _Option(Icons.admin_panel_settings_outlined, 'Admin dashboard', 'Payment review and platform controls', () => context.push('/admin')),
          const Divider(height: 24),
          SwitchListTile(contentPadding: EdgeInsets.zero, activeColor: Palette.emerald, title: const Text('Keep photos private', style: TextStyle(fontWeight: FontWeight.w600)), subtitle: Text(savingSettings.contains('private_photos') ? 'Saving…' : 'Only matched viewers can see private photos clearly', style: const TextStyle(fontSize: 12)), value: blur, onChanged: savingSettings.contains('private_photos') ? null : (v) => _updateSetting('private_photos', v)),
          SwitchListTile(contentPadding: EdgeInsets.zero, activeColor: Palette.emerald, title: const Text('Pause account', style: TextStyle(fontWeight: FontWeight.w600)), subtitle: Text(savingSettings.contains('paused') ? 'Saving…' : 'Hide your profile from new discovery', style: const TextStyle(fontSize: 12)), value: paused, onChanged: savingSettings.contains('paused') ? null : (v) => _updateSetting('paused', v)),
          _Option(Icons.block_outlined, 'Blocked users', 'Review and unblock profiles', _showBlockedUsers),
          _Option(Icons.shield_outlined, 'Privacy & security', 'Photo visibility, account safety, and sign-in', _showPrivacy),
          const SizedBox(height: 10),
          OutlinedButton.icon(onPressed: () async { try { await supabaseClient?.auth.signOut(); if (context.mounted) context.go('/'); } catch (error) { if (context.mounted) _message('Could not sign out: ${humraazErrorMessage(error)}'); } }, icon: const Icon(Icons.logout), label: const Text('Log out'), style: OutlinedButton.styleFrom(foregroundColor: Palette.emerald, padding: const EdgeInsets.all(14))),
          TextButton.icon(onPressed: deleteAccount, icon: const Icon(Icons.delete_outline, color: Colors.red), label: const Text('Delete account', style: TextStyle(color: Colors.red))),
        ],
      );

  Future<void> _updateSetting(String key, bool value) async {
    if (savingSettings.contains(key)) return;
    final previous = key == 'private_photos' ? blur : paused;
    setState(() { if (key == 'private_photos') blur = value; else paused = value; savingSettings.add(key); });
    try {
      await humraazBackend.saveProfile({key: value});
    } catch (error) {
      if (mounted) { setState(() { if (key == 'private_photos') blur = previous; else paused = previous; }); _message('Could not save this setting: ${humraazErrorMessage(error)}'); }
    } finally {
      if (mounted) setState(() => savingSettings.remove(key));
    }
  }

  Future<void> _showPlan() async {
    await showModalBottomSheet<void>(context: context, showDragHandle: true, builder: (sheetContext) => SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(24, 8, 24, 24), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Your Humraaz plan', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)), const SizedBox(height: 8), Text('Current plan: $planLabel'), const SizedBox(height: 8), const Text('Your free Basic plan is active. You can keep exploring while membership options become available.'), const SizedBox(height: 14), SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(sheetContext), child: const Text('Done')))]))));
  }

  Future<void> _showPrivacy() async {
    await showModalBottomSheet<void>(context: context, showDragHandle: true, builder: (_) => SafeArea(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Privacy & security', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)), const SizedBox(height: 12), const Text('Your selfie is private and submitted for review. Gallery photos remain private until the profile’s visibility rules allow sharing. You can pause your profile or blur photos from this screen.'), const SizedBox(height: 12), ListTile(leading: const Icon(Icons.verified_user_outlined), title: const Text('Selfie review'), subtitle: Text('${profile['selfie_status'] ?? 'No selfie submitted'}'))]))));
  }

  Future<void> _showBlockedUsers() async {
    await showModalBottomSheet<void>(context: context, showDragHandle: true, builder: (sheetContext) => SafeArea(child: SizedBox(height: 360, child: hasSupabase ? FutureBuilder<List<Map<String, dynamic>>>(future: humraazBackend.loadBlockedUsers(), builder: (context, snapshot) {
      if (snapshot.hasError) return Center(child: Padding(padding: const EdgeInsets.all(16), child: Column(mainAxisSize: MainAxisSize.min, children: [Text('Unable to load blocked users: ${humraazErrorMessage(snapshot.error!)}'), TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))])));
      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
      if (snapshot.data!.isEmpty) return const Center(child: Text('No blocked users.'));
      return ListView(children: snapshot.data!.map((row) { final id = '${row['blocked_user_id'] ?? ''}'; return ListTile(title: const Text('Blocked profile'), subtitle: Text(id), trailing: TextButton(onPressed: () async { try { await humraazBackend.unblockUser(id); if (sheetContext.mounted) Navigator.pop(sheetContext); _showBlockedUsers(); } catch (error) { if (mounted) _message('Could not unblock: ${humraazErrorMessage(error)}'); } }, child: const Text('Unblock'))); }).toList());
    }) : const Center(child: Text('Sign in to manage blocked users.')))));
  }

  void _message(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

class _Option extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;
  const _Option(this.icon, this.title, this.subtitle, this.onTap);
  @override
  Widget build(BuildContext context) => ListTile(contentPadding: EdgeInsets.zero, onTap: onTap, leading: Icon(icon, color: Palette.emerald), title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)), subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)), trailing: const Icon(Icons.chevron_right));
}
