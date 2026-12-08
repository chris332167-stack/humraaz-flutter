import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:go_router/go_router.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../core/supabase_config.dart';
import '../core/theme.dart';
import '../services/humraaz_backend.dart';
import '../services/humraaz_knowledge.dart';

class ChatScreen extends StatefulWidget {
  final String name;
  final String? threadId;
  final String? otherUserId;
  final String? profileGender;
  const ChatScreen({super.key, required this.name, this.threadId, this.otherUserId, this.profileGender});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final input = TextEditingController();
  final scroll = ScrollController();
  final tts = FlutterTts();
  final speech = stt.SpeechToText();
  final List<_Message> messages = [
    _Message('Assalam-o-Alaikum! I enjoyed reading about your family traditions.', false),
    _Message('Wa-Alaikum-Salaam! Thank you, what traditions are special to you?', true),
  ];
  bool typing = false, wali = false, listening = false, voiceReady = false, voiceReplyPending = false;
  String voiceGender = 'female';
  String? latestIncomingMessageId, voiceReplyBaselineId, lastAutoSpokenId;
  Timer? replyTimer;

  @override
  void dispose() {
    replyTimer?.cancel();
    speech.stop();
    tts.stop();
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> send([String? preset, bool voiceMessage = false]) async {
    final text = (preset ?? input.text).trim();
    if (text.isEmpty || typing) return;
    if (voiceMessage && widget.threadId != null) {
      voiceReplyPending = true;
      voiceReplyBaselineId = latestIncomingMessageId;
    }
    setState(() { messages.insert(0, _Message(text, true)); typing = true; input.clear(); });
    String? aiReply;
    Object? sendFailure;
    try {
      if (widget.threadId != null && hasSupabase) {
        await humraazBackend.sendMessage(threadId: widget.threadId!, content: text);
      } else if (widget.name.toLowerCase().contains('concierge')) {
        aiReply = humraazKnowledgeReply(text);
      }
    } catch (error) {
      voiceReplyPending = false;
      sendFailure = error;
    }
    if (sendFailure != null && hasSupabase) {
      if (mounted) {
        setState(() {
          typing = false;
          if (messages.isNotEmpty && messages.first.mine && messages.first.text == text) messages.removeAt(0);
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Message could not be sent: ${humraazErrorMessage(sendFailure)}'),
          action: SnackBarAction(label: 'Retry', onPressed: () { send(text, voiceMessage); }),
        ));
      }
      return;
    }
    if (widget.threadId != null) {
      if (mounted) setState(() => typing = false);
      return;
    }
    replyTimer?.cancel();
    replyTimer = Timer(Duration(milliseconds: 1500 + (text.length * 15).clamp(0, 900).toInt()), () {
      if (!mounted) return;
      final reply = aiReply?.trim().isNotEmpty == true
          ? aiReply!.trim()
          : 'Alhamdulillah, that sounds meaningful. What does a peaceful and happy home look like to you?';
      setState(() { typing = false; messages.insert(0, _Message(reply, false)); });
      if (voiceMessage) unawaited(speak(reply));
    });
  }

  Future<void> startVoiceMessage() async {
    if (listening) {
      await speech.stop();
      if (mounted) setState(() => listening = false);
      return;
    }
    try {
      final available = await speech.initialize(
        onStatus: (status) { if (status == 'notListening' && mounted) setState(() => listening = false); },
        onError: (_) { if (mounted) { setState(() => listening = false); _notice('Voice input is unavailable. Check microphone and speech permissions.'); } },
      );
      if (!available) {
        _notice('Speech recognition is unavailable on this device. You can type your message instead.');
        return;
      }
      if (mounted) setState(() => listening = true);
      await speech.listen(
        localeId: await _preferredSpeechLocale(),
        onResult: (result) {
          input.value = TextEditingValue(text: result.recognizedWords, selection: TextSelection.collapsed(offset: result.recognizedWords.length));
          if (result.finalResult) {
            if (mounted) setState(() => listening = false);
            send(result.recognizedWords, true);
          }
        },
      );
    } catch (_) {
      if (mounted) { setState(() => listening = false); _notice('Could not start voice input. Check your microphone permission and try again.'); }
    }
  }

  Future<String?> _preferredSpeechLocale() async {
    try {
      final locales = await speech.locales();
      for (final wanted in ['ur_PK', 'en_PK', 'ur_IN', 'en_IN']) {
        final locale = locales.where((item) => item.localeId.toLowerCase() == wanted.toLowerCase()).firstOrNull;
        if (locale != null) return locale.localeId;
      }
    } catch (_) {}
    return null;
  }

  Future<void> speak(String text) async {
    try {
      if (!voiceReady) await _configureVoice();
      await tts.speak(text);
    } catch (error) {
      if (mounted) _notice('Voice playback failed: ${humraazErrorMessage(error)}. Check that a Pakistani or South Asian speech voice is installed.');
    }
  }

  bool _voiceMatchesGender(Map<String, dynamic> voice) {
    final declaredGender = '${voice['gender'] ?? ''}'.toLowerCase();
    if (declaredGender == voiceGender) return true;
    return humraazVoiceNameMatchesGender('${voice['name'] ?? ''}', voiceGender);
  }

  Future<void> _configureVoice() async {
    try {
      final hintedGender = widget.profileGender?.toLowerCase();
      final gender = widget.otherUserId == null
          ? (hintedGender ?? '${(await humraazBackend.loadOwnProfile())?['gender'] ?? ''}').toLowerCase()
          : hintedGender == 'male' || hintedGender == 'female'
              ? hintedGender
              : await humraazBackend.loadVoiceGender(widget.otherUserId!);
      if (gender == 'male' || gender == 'female') voiceGender = gender!;
    } catch (_) {}
    final profileId = widget.otherUserId ?? supabaseClient?.auth.currentUser?.id ?? widget.name;
    final tuning = humraazVoiceTuning(profileId, voiceGender);
    try { await tts.setPitch(tuning['pitch']!); } catch (_) {}
    try { await tts.setSpeechRate(tuning['rate']!); } catch (_) {}
    try {
      final rawVoices = await tts.getVoices;
      final voices = rawVoices is List ? rawVoices.whereType<Map>().map((voice) => Map<String, dynamic>.from(voice)).toList() : <Map<String, dynamic>>[];
      final genderMatched = voices.where(_voiceMatchesGender).toList();
      final regionalOrder = ['ur-pk', 'en-pk', 'ur-in', 'en-in', 'ur', 'en-gb', 'en-us'];
      for (final locale in regionalOrder) {
        final sameLocale = voices.where((voice) => '${voice['locale'] ?? ''}'.toLowerCase().replaceAll('_', '-') == locale).toList();
        final candidates = sameLocale.where(_voiceMatchesGender).toList();
        final selectedPool = candidates.isNotEmpty ? candidates : (genderMatched.isNotEmpty ? genderMatched : sameLocale);
        if (selectedPool.isEmpty) continue;
        final selected = selectedPool[humraazVoiceSeed(profileId) % selectedPool.length];
        await tts.setLanguage('${selected['locale']}');
        await tts.setVoice({'name': '${selected['name']}', 'locale': '${selected['locale']}'});
        voiceReady = true;
        return;
      }
    } catch (_) {}
    for (final locale in ['ur-PK', 'en-PK', 'ur-IN', 'en-IN', 'en-GB']) {
      try {
        if (await tts.isLanguageAvailable(locale) == true) {
          await tts.setLanguage(locale);
          voiceReady = true;
          return;
        }
      } catch (_) {}
    }
    voiceReady = true;
  }

  void safety() => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (sheetContext) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(leading: const Icon(Icons.shield_outlined), title: const Text('Block this profile'), onTap: () async {
              Navigator.pop(sheetContext);
              if (widget.otherUserId == null) { _notice('This preview conversation has no profile account to block.'); return; }
              try { await humraazBackend.blockUser(widget.otherUserId!); if (mounted) _notice('Profile blocked. You can manage blocked users in Profile.'); }
              catch (error) { if (mounted) _notice('Could not block this profile: ${humraazErrorMessage(error)}'); }
            }),
            ListTile(leading: const Icon(Icons.flag_outlined), title: const Text('Report profile'), onTap: () async {
              Navigator.pop(sheetContext);
              if (widget.otherUserId == null) { _notice('This preview conversation has no profile account to report.'); return; }
              final controller = TextEditingController();
              final reason = await showDialog<String>(context: context, builder: (dialogContext) => AlertDialog(title: const Text('Report profile'), content: TextField(controller: controller, minLines: 2, maxLines: 4, maxLength: 1000, decoration: const InputDecoration(labelText: 'Tell us what happened')), actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: const Text('Submit'))]));
              controller.dispose();
              if (reason == null || reason.trim().length < 3) { if (reason != null) _notice('Please enter at least 3 characters so the report can be reviewed.'); return; }
              try { await humraazBackend.reportUser(widget.otherUserId!, reason); if (mounted) _notice('Report submitted to Humraaz for review.'); }
              catch (error) { if (mounted) _notice('Could not submit report: ${humraazErrorMessage(error)}'); }
            }),
          ]),
        ),
      );

  void _notice(String value) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));

  Widget _messageList(List<_Message> items, bool showTyping) => ListView.builder(
        controller: scroll,
        reverse: true,
        padding: const EdgeInsets.all(16),
        itemCount: items.length + (showTyping ? 1 : 0),
        itemBuilder: (context, index) {
          if (showTyping && index == 0) return const _TypingBubble();
          final message = items[index - (showTyping ? 1 : 0)];
          return _MessageBubble(message: message, onSpeak: () => speak(message.text));
        },
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: IconButton(onPressed: () => context.pop(), icon: const Icon(Icons.arrow_back)),
          title: Row(children: [
            const CircleAvatar(radius: 19, backgroundColor: Palette.sage, child: Icon(Icons.person, color: Palette.emerald)),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(widget.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)), const Text('A thoughtful conversation', style: TextStyle(fontSize: 11, color: Palette.muted))])),
          ]),
          actions: [IconButton(onPressed: () => speak('Assalam-o-Alaikum. How are you today?'), icon: const Icon(Icons.volume_up_outlined)), IconButton(onPressed: safety, icon: const Icon(Icons.more_vert))],
        ),
        body: SafeArea(child: Column(children: [
          Container(
            color: wali ? Palette.sage : Colors.white,
            child: SwitchListTile(dense: true, title: const Text('Wali / chaperone mode', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)), subtitle: Text(wali ? 'A trusted guardian is included' : 'Keep your conversation private', style: const TextStyle(fontSize: 11)), value: wali, activeColor: Palette.emerald, onChanged: (value) => setState(() => wali = value)),
          ),
          Expanded(
            child: widget.threadId != null && hasSupabase
                ? StreamBuilder<List<Map<String, dynamic>>>(
                    stream: humraazBackend.watchMessages(widget.threadId!),
                    builder: (context, snapshot) {
                      final rows = snapshot.data ?? [];
                      final currentUserId = supabaseClient?.auth.currentUser?.id;
                      final items = rows.map((row) => _Message('${row['body'] ?? row['content'] ?? row['message'] ?? ''}', '${row['sender_id'] ?? ''}' == currentUserId)).toList().reversed.toList();
                      if (snapshot.hasError) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [Text('Unable to load this conversation: ${humraazErrorMessage(snapshot.error!)}', textAlign: TextAlign.center), const SizedBox(height: 12), OutlinedButton.icon(onPressed: () => setState(() {}), icon: const Icon(Icons.refresh), label: const Text('Retry'))])));
                      for (final row in rows.reversed) {
                        final id = '${row['id'] ?? ''}';
                        final senderId = '${row['sender_id'] ?? ''}';
                        if (senderId != currentUserId) {
                          latestIncomingMessageId = id;
                          if (voiceReplyPending && id != voiceReplyBaselineId && id != lastAutoSpokenId) {
                            voiceReplyPending = false;
                            lastAutoSpokenId = id;
                            unawaited(speak('${row['body'] ?? row['content'] ?? row['message'] ?? ''}'));
                          }
                          break;
                        }
                      }
                      return _messageList(items, false);
                    },
                  )
                : _messageList(messages, typing),
          ),
          SizedBox(height: 42, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: ['How was your week?', 'Tell me about your family', 'What matters most to you?'].map((text) => Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: ActionChip(label: Text(text, style: const TextStyle(fontSize: 11)), onPressed: () => send(text)))).toList())),
          Padding(
            padding: EdgeInsets.fromLTRB(12, 8, 12, 12 + MediaQuery.viewInsetsOf(context).bottom * 0),
            child: Row(children: [
              Expanded(child: TextField(controller: input, textInputAction: TextInputAction.send, onSubmitted: (_) => send(), decoration: const InputDecoration(hintText: 'Write a message…', contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12)))),
              IconButton(tooltip: listening ? 'Stop voice message' : 'Record voice message', onPressed: typing ? null : startVoiceMessage, icon: Icon(listening ? Icons.mic : Icons.mic_none, color: listening ? Colors.red : Palette.emerald)),
              const SizedBox(width: 4),
              IconButton.filled(onPressed: typing ? null : () => send(), style: IconButton.styleFrom(backgroundColor: Palette.emerald), icon: const Icon(Icons.send, color: Colors.white)),
            ]),
          ),
        ])),
      );
}

class _Message {
  final String text;
  final bool mine;
  const _Message(this.text, this.mine);
}

class _MessageBubble extends StatelessWidget {
  final _Message message;
  final VoidCallback onSpeak;
  const _MessageBubble({required this.message, required this.onSpeak});

  @override
  Widget build(BuildContext context) => Align(
        alignment: message.mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 300),
          margin: const EdgeInsets.symmetric(vertical: 5),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: message.mine ? Palette.emerald : Colors.white, borderRadius: BorderRadius.circular(17)),
          child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Flexible(child: Text(message.text, style: TextStyle(color: message.mine ? Colors.white : Palette.ink))),
            if (!message.mine) IconButton(constraints: const BoxConstraints(), padding: const EdgeInsets.only(left: 8), onPressed: onSpeak, icon: const Icon(Icons.volume_up_outlined, size: 18, color: Palette.emerald)),
          ]),
        ),
      );
}

class _TypingBubble extends StatefulWidget {
  const _TypingBubble();
  @override
  State<_TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<_TypingBubble> with SingleTickerProviderStateMixin {
  late final AnimationController animation = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  @override
  void dispose() { animation.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Align(alignment: Alignment.centerLeft, child: Container(margin: const EdgeInsets.symmetric(vertical: 6), padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 12), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)), child: AnimatedBuilder(animation: animation, builder: (_, __) => Text('•  •  •', style: TextStyle(color: Palette.emerald.withValues(alpha: .35 + animation.value * .65), fontSize: 18)))));
}
