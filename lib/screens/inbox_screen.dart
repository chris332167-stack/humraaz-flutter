import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/demo_data.dart';
import '../core/supabase_config.dart';
import '../core/theme.dart';
import '../services/humraaz_backend.dart';

class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key});
  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  List<Map<String, String>> threads = demoThreads.map((row) => row.map((key, value) => MapEntry(key, value))).toList();
  bool loading = false;
  String? loadError;

  @override
  void initState() {
    super.initState();
    _loadThreads();
  }

  Future<void> _loadThreads() async {
    if (!hasSupabase || supabaseClient?.auth.currentUser == null) return;
    setState(() { loading = true; loadError = null; });
    try {
      final rows = await humraazBackend.loadThreads();
      if (!mounted) return;
      setState(() {
        final liveThreads = rows.map((row) => {
          'id': '${row['id'] ?? ''}',
          'other_user_id': '${row['other_user_id'] ?? ''}',
          'name': '${row['other_user_name'] ?? row['name'] ?? 'Your match'}',
          'gender': '${row['other_user_gender'] ?? ''}',
          'message': '${row['last_message'] ?? ''}',
          'time': '${row['updated_at'] ?? row['created_at'] ?? ''}',
          'image': '${row['photo_url'] ?? ''}',
          'voiceSampleUrl': '${row['other_user_voice_sample_url'] ?? ''}',
        }).toList();
        final starterThreads = demoThreads.map((row) => row.map((key, value) => MapEntry(key, value))).toList();
        threads = [...starterThreads, ...liveThreads];
      });
    } catch (error) {
      if (mounted) {
        setState(() { loadError = null; threads = demoThreads.map((row) => row.map((key, value) => MapEntry(key, value))).toList(); });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Live conversations could not refresh: ${humraazErrorMessage(error)}. Starter items remain available.')));
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _openThread(Map<String, String> thread) {
    final id = thread['id'];
    final otherUserId = thread['other_user_id'];
    final profileQuery = otherUserId == null || otherUserId.isEmpty ? '' : '&profileId=${Uri.encodeQueryComponent(otherUserId)}';
    final gender = '${thread['gender'] ?? ''}';
    final genderQuery = gender.isEmpty ? '' : '&gender=${Uri.encodeQueryComponent(gender)}';
    final voiceUrl = thread['voiceSampleUrl'] ?? '';
    final voiceQuery = voiceUrl.isEmpty ? '' : '&voiceSampleUrl=${Uri.encodeQueryComponent(voiceUrl)}';
    final query = id != null && id.isNotEmpty
        ? '?threadId=${Uri.encodeQueryComponent(id)}$profileQuery$genderQuery$voiceQuery'
        : gender.isEmpty ? '' : '?gender=${Uri.encodeQueryComponent(gender)}$voiceQuery';
    context.push('/chat/${Uri.encodeComponent(thread['name'] ?? 'Your match')}$query');
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(padding: EdgeInsets.fromLTRB(20, 15, 20, 3), child: Text('Your conversations', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800))),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: Text('Starter previews and your real conversations', style: TextStyle(color: Palette.muted))),
          const SizedBox(height: 17),
          if (threads.isNotEmpty) SizedBox(height: 87, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 18), children: threads.take(4).map((thread) => GestureDetector(
            onTap: () => _openThread(thread),
            child: Padding(padding: const EdgeInsets.only(right: 14), child: Column(children: [
              Stack(children: [
                CircleAvatar(radius: 27, backgroundImage: (thread['image'] ?? '').startsWith('http') ? CachedNetworkImageProvider(thread['image']!) : null, backgroundColor: Palette.sage, child: (thread['image'] ?? '').startsWith('http') ? null : const Icon(Icons.person, color: Palette.emerald)),
                if (thread['id']?.isNotEmpty == true) Positioned(right: 0, bottom: 0, child: Container(width: 12, height: 12, decoration: BoxDecoration(color: Palette.emerald, border: Border.all(color: Colors.white, width: 2), shape: BoxShape.circle))),
              ]),
              const SizedBox(height: 5),
              Text(thread['name'] ?? 'Your match', style: const TextStyle(fontSize: 11)),
            ])),
          )).toList())),
          Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 16), child: InkWell(
            onTap: () => context.push('/chat/Humraaz%20Concierge'),
            child: Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: Palette.emerald, borderRadius: BorderRadius.circular(20)), child: const Row(children: [
              Icon(Icons.auto_awesome, color: Palette.gold),
              SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Humraaz Concierge', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                Text('A private guide to thoughtful introductions', style: TextStyle(color: Colors.white70, fontSize: 12)),
              ])),
              Icon(Icons.arrow_forward_ios, size: 15, color: Colors.white),
            ]))),
          ),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 20, vertical: 4), child: Text('Messages', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17))),
          if (loading) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: loadError != null
                ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, children: [Text('Inbox could not load: $loadError', textAlign: TextAlign.center), const SizedBox(height: 12), OutlinedButton.icon(onPressed: _loadThreads, icon: const Icon(Icons.refresh), label: const Text('Retry'))])))
                : threads.isEmpty
                    ? const Center(child: Text('No conversations yet.'))
                    : ListView(children: threads.map((thread) => ListTile(
                            onTap: () => _openThread(thread),
                            leading: CircleAvatar(
                              backgroundImage: thread['image']!.startsWith('http') ? CachedNetworkImageProvider(thread['image']!) : null,
                              backgroundColor: Palette.sage,
                              child: thread['image']!.startsWith('http') ? null : const Icon(Icons.person, color: Palette.emerald),
                            ),
                            title: Text(thread['name']!, style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text(thread['message']!, maxLines: 1, overflow: TextOverflow.ellipsis),
                            trailing: Text(thread['time']!, style: const TextStyle(fontSize: 11, color: Palette.muted)),
                          )).toList()),
          ),
        ],
      );
}
