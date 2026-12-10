import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/demo_data.dart';
import '../core/theme.dart';
import '../core/supabase_config.dart';
import '../services/humraaz_backend.dart';
import '../widgets/profile_photo.dart';

class LikesScreen extends StatefulWidget {
  const LikesScreen({super.key});
  @override
  State<LikesScreen> createState() => _LikesScreenState();
}

class _LikesScreenState extends State<LikesScreen> {
  int selected = 0;
  List<MatchProfile> visible = profiles;
  bool loading = false;
  String? loadError;

  @override
  void initState() { super.initState(); _loadSelected(); }

  Future<void> _loadSelected() async {
    if (!hasSupabase || supabaseClient?.auth.currentUser == null) return;
    setState(() { loading = true; loadError = null; });
    try {
      final matchedIds = await humraazBackend.loadMatchedProfileIds();
      final ids = selected == 2
          ? matchedIds.toList()
          : (selected == 1 ? await humraazBackend.loadLikes() : await humraazBackend.loadReceivedLikes())
              .map((row) => '${selected == 1 ? row['liked_user_id'] : row['user_id'] ?? ''}')
              .where((id) => id.isNotEmpty)
              .toList();
      final profilesRows = await humraazBackend.loadProfilesByIds(ids);
      if (!mounted) return;
      setState(() {
        final liveProfiles = profilesRows.map((row) {
          final image = row['photo_url'] ?? row['avatar_url'] ?? '';
          final id = '${row['id'] ?? ''}';
          final birth = DateTime.tryParse('${row['date_of_birth'] ?? ''}');
          final age = row['age'] is int ? row['age'] as int : birth == null ? 25 : DateTime.now().year - birth.year;
          return MatchProfile(id: id, name: '${row['first_name'] ?? row['display_name'] ?? row['name'] ?? 'New Humraaz member'}', age: age, city: '${row['city'] ?? ''}', profession: '${row['profession'] ?? ''}', sect: '${row['sect'] ?? ''}', prompt: '${row['prompt'] ?? ''}', bio: '${row['bio'] ?? row['about'] ?? ''}', image: '$image', compatibility: 85, blurPhotos: row['blur_photos'] == true, matched: matchedIds.contains(id), details: row, voiceSampleUrl: row['voiceSampleUrl'] ?? row['voice_sample_url']);
        }).toList();
        visible = [...profiles, ...liveProfiles];
      });
    } catch (error) {
      if (mounted) {
        setState(() { loadError = null; visible = profiles; });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Live likes could not refresh: ${humraazErrorMessage(error)}. Starter profiles remain available.')));
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  final tabs = ['Liked You', 'Your Likes', 'Mutual Matches'];

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(padding: EdgeInsets.fromLTRB(20, 15, 20, 3), child: Text('Likes & matches', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800))),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: Text('Starter previews are marked; live likes stay real', style: TextStyle(color: Palette.muted))),
          const SizedBox(height: 14),
          SizedBox(height: 42, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 14), children: List.generate(tabs.length, (i) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: ChoiceChip(label: Text(tabs[i]), selected: selected == i, selectedColor: Palette.sage, onSelected: (_) { setState(() { selected = i; }); _loadSelected(); }),
          )))),
          if (loading) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: loadError != null
                ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [Text('Could not load this list: $loadError', textAlign: TextAlign.center), const SizedBox(height: 12), OutlinedButton.icon(onPressed: _loadSelected, icon: const Icon(Icons.refresh), label: const Text('Retry'))])))
                : visible.isEmpty
                    ? const Center(child: Text('No profiles here yet.'))
                    : GridView.builder(
                            padding: const EdgeInsets.all(14),
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: .67),
                            itemCount: visible.length,
                            itemBuilder: (context, i) => _LikeCard(profile: visible[i], onHello: () => _openChat(visible[i]), canUnlike: selected != 0 && !visible[i].id.startsWith('seed-'), onUnlike: () => _confirmUnlike(context, visible[i].id)),
                          ),
          ),
        ],
      );

  Future<void> _openChat(MatchProfile profile) async {
    if (!hasSupabase || profile.id.isEmpty || profile.id.startsWith('seed-')) {
      if (mounted) context.push('/chat/${Uri.encodeComponent(profile.name)}?gender=female');
      return;
    }
    try {
      final threadId = await humraazBackend.getOrCreateThread(profile.id);
      final gender = '${profile.details['gender'] ?? ''}';
      final genderQuery = gender.isEmpty ? '' : '&gender=${Uri.encodeQueryComponent(gender)}';
      final voiceUrl = profile.voiceSampleUrl ?? '';
      final voiceQuery = voiceUrl.isEmpty ? '' : '&voiceSampleUrl=${Uri.encodeQueryComponent(voiceUrl)}';
      if (mounted) context.push('/chat/${Uri.encodeComponent(profile.name)}?threadId=${Uri.encodeQueryComponent(threadId)}&profileId=${Uri.encodeQueryComponent(profile.id)}$genderQuery$voiceQuery');
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not open conversation: ${humraazErrorMessage(error)}'), action: SnackBarAction(label: 'Retry', onPressed: () { _openChat(profile); })));
    }
  }

  Future<void> _confirmUnlike(BuildContext context, String profileId) async {
    final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Remove this profile?'),
      content: const Text('They will no longer appear in your likes.'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Unlike'))],
    ));
    if (ok != true) return;
    try {
      if (profileId.isNotEmpty && !profileId.startsWith('seed-') && hasSupabase) await humraazBackend.removeLike(profileId);
      if (context.mounted) setState(() => visible.removeWhere((profile) => profile.id == profileId));
    } catch (error) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not remove like: ${humraazErrorMessage(error)}'), action: SnackBarAction(label: 'Retry', onPressed: () { _confirmUnlike(context, profileId); })));
      return;
    }
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile removed from likes.')));
  }
}

class _LikeCard extends StatelessWidget {
  final MatchProfile profile;
  final VoidCallback onHello, onUnlike;
  final bool canUnlike;
  const _LikeCard({required this.profile, required this.onHello, required this.onUnlike, required this.canUnlike});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(fit: StackFit.expand, children: [
          ProfilePhoto(imageUrl: profile.image.isEmpty || profile.image.startsWith('http') ? profile.image : 'https://images.unsplash.com/${profile.image}?auto=format&fit=crop&w=500&q=80', blurred: profile.blurPhotos && !profile.matched),
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.center, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black87]))),
          if (profile.id.startsWith('seed-')) Positioned(top: 10, left: 10, child: Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6), decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(14)), child: const Text('Starter preview', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)))),
          Positioned(left: 11, right: 11, bottom: 10, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${profile.name}, ${profile.age}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
            Text(profile.city, style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 7),
            SizedBox(width: double.infinity, height: 35, child: FilledButton(onPressed: onHello, style: FilledButton.styleFrom(backgroundColor: Palette.emerald, padding: EdgeInsets.zero), child: Text(profile.id.startsWith('seed-') ? 'Preview chat →' : 'Say hello →', style: const TextStyle(fontSize: 12)))),
            if (canUnlike) Align(alignment: Alignment.centerRight, child: TextButton(onPressed: onUnlike, style: TextButton.styleFrom(padding: EdgeInsets.zero, foregroundColor: Colors.white), child: const Text('Unlike'))),
          ])),
        ]),
      );
}

Future<void> showMatchCelebration(BuildContext context, MatchProfile profile) => showGeneralDialog<void>(context: context, barrierDismissible: true, barrierLabel: 'Match', pageBuilder: (_, __, ___) => _MatchOverlay(profile: profile));

class _MatchOverlay extends StatefulWidget {
  final MatchProfile profile;
  const _MatchOverlay({required this.profile});
  @override
  State<_MatchOverlay> createState() => _MatchOverlayState();
}

class _MatchOverlayState extends State<_MatchOverlay> {
  final message = TextEditingController(text: 'Assalam-o-Alaikum!');
  bool sending = false;
  @override
  void dispose() { message.dispose(); super.dispose(); }

  Future<void> _sendGreeting() async {
    if (!hasSupabase || widget.profile.id.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sign in to send a greeting.')));
      return;
    }
    setState(() => sending = true);
    try {
      final threadId = await humraazBackend.getOrCreateThread(widget.profile.id);
      await humraazBackend.sendMessage(threadId: threadId, content: message.text.trim().isEmpty ? 'Assalam-o-Alaikum!' : message.text.trim());
      if (!mounted) return;
      final router = GoRouter.of(context);
      final gender = '${widget.profile.details['gender'] ?? ''}';
      final genderQuery = gender.isEmpty ? '' : '&gender=${Uri.encodeQueryComponent(gender)}';
      Navigator.pop(context);
      router.push('/chat/${Uri.encodeComponent(widget.profile.name)}?threadId=${Uri.encodeQueryComponent(threadId)}&profileId=${Uri.encodeQueryComponent(widget.profile.id)}$genderQuery');
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not send greeting: ${humraazErrorMessage(error)}'), action: SnackBarAction(label: 'Retry', onPressed: _sendGreeting)));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Palette.emerald,
        body: SafeArea(child: Center(child: Padding(padding: const EdgeInsets.all(25), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.auto_awesome, color: Palette.gold, size: 42), const SizedBox(height: 16),
          const Text('It’s a match!', style: TextStyle(color: Colors.white, fontSize: 35, fontWeight: FontWeight.w800)),
          const Text('A beautiful beginning, inshaAllah.', style: TextStyle(color: Colors.white70)), const SizedBox(height: 30),
          CircleAvatar(radius: 72, backgroundColor: Palette.sage, backgroundImage: widget.profile.image.isEmpty ? null : CachedNetworkImageProvider(widget.profile.image.startsWith('http') ? widget.profile.image : 'https://images.unsplash.com/${widget.profile.image}?auto=format&fit=crop&w=500&q=80'), child: widget.profile.image.isEmpty ? const Icon(Icons.person, size: 65, color: Palette.emerald) : null),
          const SizedBox(height: 25), TextField(controller: message, decoration: const InputDecoration(filled: true, fillColor: Colors.white, hintText: 'Say Assalam-o-Alaikum')),
          const SizedBox(height: 12), SizedBox(width: double.infinity, child: FilledButton(onPressed: sending ? null : _sendGreeting, child: sending ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Send a greeting'))),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Keep discovering', style: TextStyle(color: Colors.white))),
        ])))));
}
