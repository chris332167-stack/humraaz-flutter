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
  bool blur = true, paused = false;
  final Set<String> savingSettings = {};
  bool get isAdmin => supabaseClient?.auth.currentUser?.email?.toLowerCase() == adminEmail;

  Future<void> deleteAccount() async {
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Delete your account?'),
      content: const Text('This permanently removes your account and profile. This action cannot be undone.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep account')),
        TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Continue')),
      ],
    ));
    if (confirmed != true || !mounted) return;
    final finalConfirm = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('One last confirmation'),
      content: const Text('Are you certain you want to delete your Humraaz account?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete account')),
      ],
    ));
    if (finalConfirm == true) {
      try {
        await humraazBackend.deleteOwnAccount();
        await supabaseClient?.auth.signOut();
        if (mounted) context.go('/');
      } catch (error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Account deletion failed: $error'), action: SnackBarAction(label: 'Retry', onPressed: deleteAccount)));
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
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: Palette.sage, borderRadius: BorderRadius.circular(21)),
            child: Row(children: [
              SizedBox(width: 70, height: 70, child: Stack(alignment: Alignment.center, children: [
                const CircularProgressIndicator(value: .78, strokeWidth: 7, backgroundColor: Colors.white, color: Palette.emerald),
                const Text('78%', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Palette.emerald)),
              ])),
              const SizedBox(width: 15),
              const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Your story is taking shape', style: TextStyle(fontWeight: FontWeight.bold)),
                Text('Add a voice intro to stand out', style: TextStyle(fontSize: 12, color: Palette.muted)),
              ])),
              const Icon(Icons.chevron_right),
            ]),
          ),
          const SizedBox(height: 14),
          _Option(Icons.photo_library_outlined, 'Photos & verification', 'Manage your photos and identity badge', () => _message('Photo studio coming next')),
          _Option(Icons.workspace_premium_outlined, 'Your plan', 'Explore Humraaz Plus', () => _message('Plan details')),
          if (isAdmin) _Option(Icons.admin_panel_settings_outlined, 'Admin dashboard', 'Payment review and platform controls', () => context.push('/admin')),
          const Divider(height: 24),
          SwitchListTile(contentPadding: EdgeInsets.zero, activeColor: Palette.emerald, title: const Text('Blur photos for unapproved profiles', style: TextStyle(fontWeight: FontWeight.w600)), subtitle: Text(savingSettings.contains('blur_photos') ? 'Saving…' : 'Reveal photos to approved matches', style: const TextStyle(fontSize: 12)), value: blur, onChanged: savingSettings.contains('blur_photos') ? null : (v) => _updateSetting('blur_photos', v, () => blur = v)),
          SwitchListTile(contentPadding: EdgeInsets.zero, activeColor: Palette.emerald, title: const Text('Pause account', style: TextStyle(fontWeight: FontWeight.w600)), subtitle: Text(savingSettings.contains('paused') ? 'Saving…' : 'Hide your profile from new discovery', style: const TextStyle(fontSize: 12)), value: paused, onChanged: savingSettings.contains('paused') ? null : (v) => _updateSetting('paused', v, () => paused = v)),
          _Option(Icons.block_outlined, 'Blocked users', 'Review and unblock profiles', _showBlockedUsers),
          _Option(Icons.shield_outlined, 'Safety & privacy', 'Your comfort comes first', () => _message('Safety settings')),
          const SizedBox(height: 10),
          OutlinedButton.icon(onPressed: () async { await supabaseClient?.auth.signOut(); if (context.mounted) context.go('/'); }, icon: const Icon(Icons.logout), label: const Text('Log out'), style: OutlinedButton.styleFrom(foregroundColor: Palette.emerald, padding: const EdgeInsets.all(14))),
          TextButton.icon(onPressed: deleteAccount, icon: const Icon(Icons.delete_outline, color: Colors.red), label: const Text('Delete account', style: TextStyle(color: Colors.red))),
        ],
      );

  Future<void> _updateSetting(String key, bool value, void Function() update) async {
    if (savingSettings.contains(key)) return;
    setState(() { update(); savingSettings.add(key); });
    if (!hasSupabase) { setState(() => savingSettings.remove(key)); return; }
    try { await humraazBackend.saveProfile({key: value}); } catch (error) {
      if (mounted) { setState(() { if (key == 'blur_photos') blur = !value; if (key == 'paused') paused = !value; }); _message('Could not save this setting: $error'); }
    } finally {
      if (mounted) setState(() => savingSettings.remove(key));
    }
  }

  Future<void> _showBlockedUsers() async {
    await showModalBottomSheet<void>(context: context, showDragHandle: true, builder: (context) => SafeArea(child: SizedBox(height: 360, child: hasSupabase ? FutureBuilder<List<Map<String, dynamic>>>(future: humraazBackend.loadBlockedUsers(), builder: (context, snapshot) { if (snapshot.hasError) return const Center(child: Text('Unable to load blocked users.')); if (!snapshot.hasData) return const Center(child: CircularProgressIndicator()); if (snapshot.data!.isEmpty) return const Center(child: Text('No blocked users.')); return ListView(children: snapshot.data!.map((row) { final id = '${row['blocked_user_id'] ?? ''}'; return ListTile(title: Text('${row['name'] ?? 'Blocked profile'}'), subtitle: Text(id), trailing: TextButton(onPressed: () async { await humraazBackend.unblockUser(id); if (context.mounted) Navigator.pop(context); }, child: const Text('Unblock'))); }).toList()); }) : const Center(child: Text('Sign in to manage blocked users.')))));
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
