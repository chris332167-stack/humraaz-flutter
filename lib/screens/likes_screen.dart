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
  @override void initState() { super.initState(); _loadSelected(); }
  Future<void> _loadSelected() async {
    if (!hasSupabase || supabaseClient?.auth.currentUser == null || selected > 2) return;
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
      setState(() { visible = profilesRows.map((row) { final raw = row['photos']; final image = row['photo_url'] ?? row['avatar_url'] ?? (raw is List && raw.isNotEmpty ? raw.first : 'photo-1534528741775-53994a69daeb'); final id = '${row['id'] ?? ''}'; return MatchProfile(id: id, name: '${row['first_name'] ?? row['name'] ?? 'Member'}', age: row['age'] is int ? row['age'] as int : 25, city: '${row['city'] ?? ''}', profession: '${row['profession'] ?? ''}', sect: '${row['sect'] ?? ''}', prompt: '${row['prompt'] ?? ''}', bio: '${row['bio'] ?? ''}', image: '$image', compatibility: 85, blurPhotos: row['blur_photos'] == true, matched: matchedIds.contains(id)); }).toList(); });
    } catch (_) {}
  }
  final tabs = ['Liked You', 'Your Likes', 'Mutual Matches', 'Visitors'];

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(padding: EdgeInsets.fromLTRB(20, 15, 20, 3), child: Text('Likes & matches', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800))),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: Text('Meaningful connections start here', style: TextStyle(color: Palette.muted))),
          const SizedBox(height: 14),
          SizedBox(
            height: 42,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              children: List.generate(tabs.length, (i) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(label: Text(tabs[i]), selected: selected == i, selectedColor: Palette.sage, onSelected: (_) { setState(() { selected = i; visible = profiles; }); _loadSelected(); }),
              )),
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(14),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: .67),
              itemCount: visible.length,
              itemBuilder: (context, i) => _LikeCard(
                profile: visible[i],
                onHello: () => context.push('/chat/${Uri.encodeComponent(visible[i].name)}'),
                onUnlike: () => _confirmUnlike(context, visible[i].id),
              ),
            ),
          ),
        ],
      );

  Future<void> _confirmUnlike(BuildContext context, String profileId) async {
    final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Remove this profile?'),
      content: const Text('They will no longer appear in your likes.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Unlike')),
      ],
    ));
    if (ok == true) {
      try { if (profileId.isNotEmpty && hasSupabase) await humraazBackend.removeLike(profileId); } catch (_) {}
      if (context.mounted) { setState(() => visible.removeWhere((profile) => profile.id == profileId)); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile removed from likes.'))); }
    }
  }
}

class _LikeCard extends StatelessWidget {
  final MatchProfile profile;
  final VoidCallback onHello, onUnlike;
  const _LikeCard({required this.profile, required this.onHello, required this.onUnlike});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(fit: StackFit.expand, children: [
          ProfilePhoto(imageUrl: profile.image.startsWith('http') ? profile.image : 'https://images.unsplash.com/${profile.image}?auto=format&fit=crop&w=500&q=80', blurred: profile.blurPhotos && !profile.matched),
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.center, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black87]))),
          Positioned(left: 11, right: 11, bottom: 10, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${profile.name}, ${profile.age}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
            Text(profile.city, style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 7),
            SizedBox(width: double.infinity, height: 35, child: FilledButton(onPressed: onHello, style: FilledButton.styleFrom(backgroundColor: Palette.emerald, padding: EdgeInsets.zero), child: const Text('Say hello →', style: TextStyle(fontSize: 12)))),
            Align(alignment: Alignment.centerRight, child: TextButton(onPressed: onUnlike, style: TextButton.styleFrom(padding: EdgeInsets.zero, foregroundColor: Colors.white), child: const Text('Unlike'))),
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
  @override
  void dispose() { message.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Palette.emerald,
        body: SafeArea(child: Center(child: Padding(padding: const EdgeInsets.all(25), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.auto_awesome, color: Palette.gold, size: 42),
          const SizedBox(height: 16),
          const Text('It’s a match!', style: TextStyle(color: Colors.white, fontSize: 35, fontWeight: FontWeight.w800)),
          const Text('A beautiful beginning, inshaAllah.', style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 30),
          CircleAvatar(radius: 72, backgroundImage: CachedNetworkImageProvider('https://images.unsplash.com/${widget.profile.image}?auto=format&fit=crop&w=500&q=80')),
          const SizedBox(height: 25),
          TextField(controller: message, decoration: const InputDecoration(filled: true, fillColor: Colors.white, hintText: 'Say Assalam-o-Alaikum')),
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: FilledButton(onPressed: () { Navigator.pop(context); context.push('/chat/${Uri.encodeComponent(widget.profile.name)}'); }, child: const Text('Send a greeting'))),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Keep discovering', style: TextStyle(color: Colors.white))),
        ])))));
}
