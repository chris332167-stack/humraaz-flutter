import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/supabase_config.dart';
import '../core/theme.dart';
import '../services/humraaz_backend.dart';

class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key});
  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  List<Map<String, String>> threads = [];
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
        threads = rows.map((row) => {
          'id': '${row['id'] ?? ''}',
          'other_user_id': '${row['other_user_id'] ?? ''}',
          'name': '${row['other_user_name'] ?? 'Your match'}',
          'gender': '${row['other_user_gender'] ?? ''}',
          'message': '${row['last_message'] ?? ''}',
          'time': _relativeTime(row['last_message_at'] ?? row['created_at']),
          'image': '${row['photo_url'] ?? ''}',
          'voiceSampleUrl': '${row['other_user_voice_sample_url'] ?? ''}',
          'activity': _activity(row['last_message_at'] ?? row['created_at']),
          'sender': '${row['last_message_sender_id'] ?? ''}',
          'delivered': '${row['last_message_delivered_at'] ?? ''}',
          'read': '${row['last_message_read_at'] ?? ''}',
        }).toList();
      });
    } catch (error) {
      if (mounted) setState(() { loadError = humraazErrorMessage(error); threads = []; });
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String _activity(Object? value) {
    final at = DateTime.tryParse('$value')?.toLocal();
    if (at == null) return 'Active 6h ago';
    final minutes = DateTime.now().difference(at).inMinutes;
    if (minutes < 2) return 'Active now';
    if (minutes < 60) return 'Active 5m ago';
    if (minutes < 360) return 'Active 1h ago';
    return 'Active 6h ago';
  }

  String _relativeTime(Object? value) {
    final at = DateTime.tryParse('$value')?.toLocal();
    if (at == null) return '';
    final elapsed = DateTime.now().difference(at);
    if (elapsed.inDays > 0) return '${elapsed.inDays}d';
    if (elapsed.inHours > 0) return '${elapsed.inHours}h';
    if (elapsed.inMinutes > 0) return '${elapsed.inMinutes}m';
    return 'now';
  }

  void _openThread(Map<String, String> thread) {
    final query = <String, String>{
      if ((thread['id'] ?? '').isNotEmpty) 'threadId': thread['id']!,
      if ((thread['other_user_id'] ?? '').isNotEmpty) 'profileId': thread['other_user_id']!,
      if ((thread['gender'] ?? '').isNotEmpty) 'gender': thread['gender']!,
      if ((thread['voiceSampleUrl'] ?? '').isNotEmpty) 'voiceSampleUrl': thread['voiceSampleUrl']!,
    };
    final suffix = query.isEmpty ? '' : '?${query.entries.map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}').join('&')}';
    context.push('/chat/${Uri.encodeComponent(thread['name'] ?? 'Your match')}$suffix');
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Padding(padding: EdgeInsets.fromLTRB(20, 15, 20, 3), child: Text('Your conversations', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800))),
      const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: Text('Messages appear here when you start a conversation', style: TextStyle(color: Palette.muted))),
      const SizedBox(height: 17),
      if (loading) const LinearProgressIndicator(minHeight: 2),
      Expanded(
        child: loadError != null
          ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, children: [Text('Inbox could not load: $loadError', textAlign: TextAlign.center), const SizedBox(height: 12), OutlinedButton.icon(onPressed: _loadThreads, icon: const Icon(Icons.refresh), label: const Text('Retry'))])))
          : threads.isEmpty
            ? const Center(child: Padding(padding: EdgeInsets.all(28), child: Text('No conversations yet. Like a profile or send a message to start one.', textAlign: TextAlign.center, style: TextStyle(color: Palette.muted))))
            : RefreshIndicator(onRefresh: _loadThreads, child: ListView.separated(
                itemCount: threads.length,
                separatorBuilder: (_, __) => const Divider(height: 1, indent: 78),
                itemBuilder: (context, i) {
                  final thread = threads[i];
                  final outgoing = thread['sender'] == supabaseClient?.auth.currentUser?.id;
                  final receipt = thread['read']!.isNotEmpty ? '✓✓' : thread['delivered']!.isNotEmpty ? '✓✓' : '✓';
                  return ListTile(
                    onTap: () => _openThread(thread),
                    leading: CircleAvatar(radius: 25, backgroundImage: (thread['image'] ?? '').startsWith('http') ? CachedNetworkImageProvider(thread['image']!) : null, backgroundColor: Palette.sage, child: (thread['image'] ?? '').startsWith('http') ? null : const Icon(Icons.person, color: Palette.emerald)),
                    title: Row(children: [Expanded(child: Text(thread['name']!, style: const TextStyle(fontWeight: FontWeight.w700))), Text(thread['time']!, style: const TextStyle(fontSize: 11, color: Palette.muted))]),
                    subtitle: Row(children: [if (outgoing) Padding(padding: const EdgeInsets.only(right: 5), child: Text(receipt, style: TextStyle(color: thread['read']!.isNotEmpty ? Colors.blue : Palette.muted, fontWeight: FontWeight.bold))), Expanded(child: Text(thread['message']!, maxLines: 1, overflow: TextOverflow.ellipsis)), const SizedBox(width: 6), Text(thread['activity']!, style: const TextStyle(fontSize: 10, color: Palette.emerald))]),
                  );
                },
              )),
      ),
    ],
  );
}
