import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:just_audio/just_audio.dart';
import 'package:record/record.dart';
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
  final String? voiceSampleUrl;
  const ChatScreen({super.key, required this.name, this.threadId, this.otherUserId, this.profileGender, this.voiceSampleUrl});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final input = TextEditingController();
  final scroll = ScrollController();
  final tts = FlutterTts();
  final audioPlayer = AudioPlayer();
  final recorder = AudioRecorder();
  final imagePicker = ImagePicker();
  final speech = stt.SpeechToText();
  final List<_Message> messages = [];
  final List<Map<String, dynamic>> _chatHistory = [];
  Map<String, dynamic> recipientProfile = {};
  bool typing = false, wali = false, listening = false, recording = false, voiceReady = false, voiceReplyPending = false;
  String voiceGender = 'female';
  String? latestIncomingMessageId, voiceReplyBaselineId, lastAutoSpokenId;
  Timer? replyTimer, recordingTimer;
  int recordingSeconds = 0;

  @override
  void dispose() {
    replyTimer?.cancel();
    recordingTimer?.cancel();
    speech.stop();
    tts.stop();
    audioPlayer.dispose();
    recorder.dispose();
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
      final contextHistory = [..._chatHistory, {'role': 'user', 'content': text}];
      recipientProfile = {'name': widget.name, 'gender': widget.profileGender};
      if (widget.threadId != null && hasSupabase) {
        await humraazBackend.sendMessage(threadId: widget.threadId!, content: text);
        if (widget.otherUserId != null) {
          try { recipientProfile = await humraazBackend.loadChatProfile(widget.otherUserId!); } catch (_) {}
        }
        try {
          aiReply = await humraazBackend.humraazChatReply(message: text, history: contextHistory, recipientProfile: recipientProfile);
        } catch (_) {
          aiReply = humraazKnowledgeReply(text, profile: recipientProfile, history: contextHistory);
        }
        await humraazBackend.sendBotReply(threadId: widget.threadId!, content: aiReply!);
      } else if (widget.name.toLowerCase().contains('concierge')) {
        aiReply = humraazKnowledgeReply(text, profile: recipientProfile, history: contextHistory);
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
    final profilePace = humraazVoiceSeed(_profileId) % 1100;
    replyTimer = Timer(Duration(milliseconds: 1100 + profilePace + (text.length * 18).clamp(0, 1200).toInt()), () {
      if (!mounted) return;
      final reply = aiReply?.trim().isNotEmpty == true
          ? aiReply!.trim()
          : humraazKnowledgeReply(text, profile: recipientProfile, history: [..._chatHistory, {'role': 'user', 'content': text}]);
      setState(() {
        typing = false;
        messages.insert(0, _Message(reply, false));
        if (widget.threadId == null) {
          _chatHistory.addAll([{'role': 'user', 'content': text}, {'role': 'assistant', 'content': reply}]);
        }
      });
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

  Future<void> _pickAndUploadPhoto() async {
    if (widget.threadId == null || !hasSupabase) {
      _notice('Photo sharing is available inside a live conversation.');
      return;
    }
    try {
      final photo = await imagePicker.pickImage(source: ImageSource.gallery, imageQuality: 85);
      if (photo == null) return;
      await humraazBackend.uploadChatMedia(threadId: widget.threadId!, bytes: await photo.readAsBytes(), mediaType: 'image', extension: 'jpg', contentType: 'image/jpeg');
    } catch (error) {
      if (mounted) _notice('Photo upload failed: ${humraazErrorMessage(error)}');
    }
  }

  Future<void> _toggleVoiceNote() async {
    if (recording) {
      recordingTimer?.cancel();
      try {
        final path = await recorder.stop();
        if (mounted) setState(() => recording = false);
        if (path != null) await _uploadVoiceNote(path);
      } catch (error) {
        if (mounted) { setState(() => recording = false); _notice('Voice note could not be saved: ${humraazErrorMessage(error)}'); }
      }
      return;
    }
    if (widget.threadId == null || !hasSupabase) {
      _notice('Voice notes are available inside a live conversation.');
      return;
    }
    try {
      if (!await recorder.hasPermission()) {
        _notice('Microphone permission is required to record a voice note.');
        return;
      }
      final path = '${Directory.systemTemp.path}/humraaz_${DateTime.now().microsecondsSinceEpoch}.m4a';
      await recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: path);
      recordingSeconds = 0;
      if (mounted) setState(() => recording = true);
      recordingTimer?.cancel();
      recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) { if (mounted && recording) setState(() => recordingSeconds++); });
    } catch (error) {
      if (mounted) _notice('Voice recording could not start: ${humraazErrorMessage(error)}');
    }
  }

  Future<void> _uploadVoiceNote(String path) async {
    try {
      await humraazBackend.uploadChatMedia(threadId: widget.threadId!, bytes: await File(path).readAsBytes(), mediaType: 'audio', extension: 'm4a', contentType: 'audio/mp4');
    } catch (error) {
      if (mounted) _notice('Voice note upload failed: ${humraazErrorMessage(error)}');
    } finally {
      try { await File(path).delete(); } catch (_) {}
    }
  }

  Future<void> _playMedia(String path) async {
    try {
      await audioPlayer.stop();
      await tts.stop();
      final url = await humraazBackend.resolveStorageUrl('chat-media', path);
      await audioPlayer.setUrl(url);
      unawaited(audioPlayer.play());
    } catch (error) {
      if (mounted) _notice('Could not play inbox media: ${humraazErrorMessage(error)}');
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

  String get _profileId => widget.otherUserId ?? supabaseClient?.auth.currentUser?.id ?? widget.name;

  String? _boundarySample(String text) {
    final lower = text.toLowerCase();
    if (RegExp(r'\b(selfie|photo|picture|pic)\b').hasMatch(lower)) return 'boundary_selfie.mp3';
    if (RegExp(r'\b(whatsapp|phone number|instagram|social handle)\b').hasMatch(lower)) return 'boundary_whatsapp.mp3';
    if (RegExp(r'\b(meetup|meet up|meet|date|coffee|dinner|milna|mulaqat)\b').hasMatch(lower)) return 'boundary_meetup.mp3';
    return null;
  }

  Future<void> speak(String text) async {
    try {
      await audioPlayer.stop();
      await tts.stop();
      final profileSample = widget.voiceSampleUrl?.trim();
      final samplePath = profileSample?.isNotEmpty == true ? profileSample : _boundarySample(text);
      if (samplePath != null) {
        try {
          final url = await humraazBackend.resolveStorageUrl('voice-samples', samplePath);
          await audioPlayer.setUrl(url);
          unawaited(audioPlayer.play());
          return;
        } catch (_) {}
      }
      if (!voiceReady) await _configureVoice();
      try {
        final tuning = humraazVoiceTuning(_profileId, voiceGender);
        final neural = await humraazBackend.synthesizeVoice(text: text, gender: voiceGender, profileId: _profileId, pitch: tuning['pitch']!, rate: tuning['rate']!);
        if (await _playNeuralResponse(neural)) return;
      } catch (_) {}
      if (!voiceReady) await _configureVoice();
      await tts.speak(text);
    } catch (error) {
      if (mounted) _notice('Voice playback failed: ${humraazErrorMessage(error)}');
    }
  }

  Future<bool> _playNeuralResponse(dynamic response) async {
    if (response is Uint8List) {
      await audioPlayer.setAudioSource(AudioSource.uri(Uri.dataFromBytes(response, mimeType: 'audio/mpeg')));
      unawaited(audioPlayer.play());
      return true;
    }
    if (response is List<int>) {
      await audioPlayer.setAudioSource(AudioSource.uri(Uri.dataFromBytes(response, mimeType: 'audio/mpeg')));
      unawaited(audioPlayer.play());
      return true;
    }
    if (response is String && response.trim().isNotEmpty) {
      await audioPlayer.setUrl(await humraazBackend.resolveStorageUrl('voice-samples', response));
      unawaited(audioPlayer.play());
      return true;
    }
    if (response is! Map) return false;
    final data = Map<String, dynamic>.from(response);
    final encoded = data['audio_base64'] ?? data['audio'];
    if (encoded is String && encoded.isNotEmpty) {
      final bytes = base64Decode(encoded.contains(',') ? encoded.substring(encoded.indexOf(',') + 1) : encoded);
      final mime = '${data['content_type'] ?? 'audio/mpeg'}';
      await audioPlayer.setAudioSource(AudioSource.uri(Uri.dataFromBytes(bytes, mimeType: mime)));
      unawaited(audioPlayer.play());
      return true;
    }
    final audioUrl = data['audio_url'] ?? data['audioUrl'] ?? data['url'] ?? data['path'];
    if (audioUrl is String && audioUrl.isNotEmpty) {
      await audioPlayer.setUrl(await humraazBackend.resolveStorageUrl('voice-samples', audioUrl));
      unawaited(audioPlayer.play());
      return true;
    }
    return false;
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
    final tuning = humraazVoiceTuning(_profileId, voiceGender);
    try { await tts.setPitch(tuning['pitch']!); } catch (_) {}
    try { await tts.setSpeechRate(tuning['rate']!); } catch (_) {}
    try {
      final rawVoices = await tts.getVoices;
      final voices = rawVoices is List ? rawVoices.whereType<Map>().map((voice) => Map<String, dynamic>.from(voice)).toList() : <Map<String, dynamic>>[];
      final genderMatched = voices.where(_voiceMatchesGender).toList();
      const preferredLocales = ['ur-pk', 'en-pk', 'ur-in', 'en-in', 'en-gb', 'en-us'];
      for (final locale in preferredLocales) {
        final candidates = genderMatched.where((voice) => '${voice['locale'] ?? ''}'.toLowerCase().replaceAll('_', '-') == locale).toList();
        if (candidates.isEmpty) continue;
        final selected = candidates[humraazVoiceSeed(_profileId) % candidates.length];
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

  _Message _messageFromRow(Map<String, dynamic> row, String? currentUserId) {
    final rawBody = '${row['body'] ?? row['content'] ?? row['message'] ?? ''}';
    var body = rawBody;
    var mediaUrl = '${row['media_url'] ?? ''}';
    var mediaType = '${row['media_type'] ?? ''}';
    if (mediaUrl.isEmpty && rawBody.trimLeft().startsWith('{')) {
      try {
        final decoded = jsonDecode(rawBody);
        if (decoded is Map && decoded['kind'] == 'audio') {
          mediaUrl = '${decoded['path'] ?? ''}';
          mediaType = 'audio';
          body = '';
        }
      } catch (_) {}
    }
    final mine = '${row['sender_id'] ?? ''}' == currentUserId;
    final receipt = !mine ? null : row['read_at'] != null ? 'seen' : row['delivered_at'] != null ? 'delivered' : 'sent';
    if (mediaUrl.isEmpty) return _Message(body, mine, receipt: receipt);
    if (mediaType.isEmpty) mediaType = mediaUrl.toLowerCase().endsWith('.m4a') || mediaUrl.toLowerCase().endsWith('.mp3') ? 'audio' : 'image';
    return _Message(body, mine, mediaUrl: mediaUrl, mediaType: mediaType, receipt: receipt);
  }

  Widget _messageList(List<_Message> items, bool showTyping) => ListView.builder(
        controller: scroll,
        reverse: true,
        padding: const EdgeInsets.all(16),
        itemCount: items.length + (showTyping ? 1 : 0),
        itemBuilder: (context, index) {
          if (showTyping && index == 0) return const _TypingBubble();
          final message = items[index - (showTyping ? 1 : 0)];
          return _MessageBubble(message: message, onSpeak: () => speak(message.text), onPlayMedia: message.mediaUrl == null ? null : () => _playMedia(message.mediaUrl!));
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
                      final orderedRows = rows.toList()..sort((a, b) => '${a['created_at'] ?? ''}'.compareTo('${b['created_at'] ?? ''}'));
                      final currentUserId = supabaseClient?.auth.currentUser?.id;
                      _chatHistory
                        ..clear()
                        ..addAll(orderedRows.skip(orderedRows.length > 20 ? orderedRows.length - 20 : 0).map((row) => {
                          'role': '${row['sender_id'] ?? ''}' == currentUserId ? 'user' : 'assistant',
                          'content': '${row['body'] ?? ''}',
                        }));
                      final items = orderedRows.map((row) => _messageFromRow(row, currentUserId)).where((message) => message.text.trim().isNotEmpty || message.mediaUrl?.trim().isNotEmpty == true).toList().reversed.toList();
                      if (snapshot.hasError) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [Text('Unable to load this conversation: ${humraazErrorMessage(snapshot.error!)}', textAlign: TextAlign.center), const SizedBox(height: 12), OutlinedButton.icon(onPressed: () => setState(() {}), icon: const Icon(Icons.refresh), label: const Text('Retry'))])));
                      for (final row in rows.reversed) {
                        final id = '${row['id'] ?? ''}';
                        final senderId = '${row['sender_id'] ?? ''}';
                        if (senderId != currentUserId) {
                          latestIncomingMessageId = id;
                          if (voiceReplyPending && id != voiceReplyBaselineId && id != lastAutoSpokenId) {
                            voiceReplyPending = false;
                            lastAutoSpokenId = id;
                            final incoming = _messageFromRow(row, currentUserId);
                            if (incoming.mediaType == 'audio' && incoming.mediaUrl != null) {
                              unawaited(_playMedia(incoming.mediaUrl!));
                            } else if (incoming.text.trim().isNotEmpty) {
                              unawaited(speak(incoming.text));
                            }
                          }
                          break;
                        }
                      }
                      return _messageList(items, typing);
                    },
                  )
                : _messageList(messages, typing),
          ),
          SizedBox(height: 42, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: ['How was your week?', 'Tell me about your family', 'What matters most to you?'].map((text) => Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: ActionChip(label: Text(text, style: const TextStyle(fontSize: 11)), onPressed: () => send(text)))).toList())),
          Padding(
            padding: EdgeInsets.fromLTRB(12, 8, 12, 12 + MediaQuery.viewInsetsOf(context).bottom * 0),
            child: Row(children: [
              IconButton(tooltip: 'Upload photo', onPressed: typing ? null : _pickAndUploadPhoto, icon: const Icon(Icons.photo_outlined, color: Palette.emerald)),
              IconButton(tooltip: recording ? 'Stop and send voice note' : 'Record voice note', onPressed: typing ? null : _toggleVoiceNote, icon: Icon(recording ? Icons.stop_circle_outlined : Icons.graphic_eq, color: recording ? Colors.red : Palette.emerald)),
              Expanded(child: recording ? _RecordingWaveform(seconds: recordingSeconds) : TextField(controller: input, textInputAction: TextInputAction.send, onSubmitted: (_) => send(), decoration: const InputDecoration(hintText: 'Write a message…', contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12)))),
              IconButton(tooltip: listening ? 'Stop speech input' : 'Dictate message', onPressed: typing ? null : startVoiceMessage, icon: Icon(listening ? Icons.mic : Icons.mic_none, color: listening ? Colors.red : Palette.emerald)),
              IconButton.filled(onPressed: typing ? null : () => send(), style: IconButton.styleFrom(backgroundColor: Palette.emerald), icon: const Icon(Icons.send, color: Colors.white)),
            ]),
          ),
        ])),
      );
}

class _Message {
  final String text;
  final bool mine;
  final String? mediaUrl, mediaType, receipt;
  const _Message(this.text, this.mine, {this.mediaUrl, this.mediaType, this.receipt});
}

class _MessageBubble extends StatelessWidget {
  final _Message message;
  final VoidCallback onSpeak;
  final VoidCallback? onPlayMedia;
  const _MessageBubble({required this.message, required this.onSpeak, this.onPlayMedia});

  @override
  Widget build(BuildContext context) => Align(
        alignment: message.mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 300),
          margin: const EdgeInsets.symmetric(vertical: 5),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: message.mine ? Palette.emerald : Colors.white, borderRadius: BorderRadius.circular(17)),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (message.mediaUrl?.trim().isNotEmpty == true && message.mediaType == 'image')
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 230,
                  height: 210,
                  child: FutureBuilder<String>(
                    future: humraazBackend.resolveStorageUrl('chat-media', message.mediaUrl!),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) return const Center(child: Text('Could not load inbox media'));
                      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                      return Image.network(snapshot.data!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Center(child: Text('Could not load inbox media')));
                    },
                  ),
                ),
              ),
            if (message.mediaUrl?.trim().isNotEmpty == true && message.mediaType == 'audio')
              TextButton.icon(onPressed: onPlayMedia, icon: const Icon(Icons.play_circle_outline), label: Text(message.mine ? 'Play voice note' : 'Play voice reply')),
            if (message.text.trim().isNotEmpty) Text(message.text, style: TextStyle(color: message.mine ? Colors.white : Palette.ink)),
            if (message.mine && message.receipt != null) Align(alignment: Alignment.centerRight, child: Icon(message.receipt == 'seen' ? Icons.done_all : message.receipt == 'delivered' ? Icons.done_all : Icons.done, size: 15, color: message.receipt == 'seen' ? Colors.lightBlueAccent : message.mine ? Colors.white70 : Palette.muted)),
            if (!message.mine && message.text.trim().isNotEmpty) Align(alignment: Alignment.centerRight, child: IconButton(constraints: const BoxConstraints(), padding: const EdgeInsets.only(left: 8), onPressed: onSpeak, icon: const Icon(Icons.volume_up_outlined, size: 18, color: Palette.emerald))),
          ]),
        ),
      );
}

class _RecordingWaveform extends StatefulWidget {
  final int seconds;
  const _RecordingWaveform({required this.seconds});
  @override
  State<_RecordingWaveform> createState() => _RecordingWaveformState();
}

class _RecordingWaveformState extends State<_RecordingWaveform> with SingleTickerProviderStateMixin {
  late final AnimationController _animation = AnimationController(vsync: this, duration: const Duration(milliseconds: 650))..repeat();
  @override
  void dispose() { _animation.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Row(children: [
    const Icon(Icons.fiber_manual_record, color: Colors.red, size: 12),
    const SizedBox(width: 6),
    Text('${widget.seconds ~/ 60}:${(widget.seconds % 60).toString().padLeft(2, '0')}'),
    const SizedBox(width: 8),
    Expanded(child: AnimatedBuilder(animation: _animation, builder: (_, __) => Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: List.generate(14, (i) => Container(width: 3, height: 6 + 20 * (0.5 + 0.5 * math.sin(_animation.value * math.pi * 2 + i * .8)).abs(), decoration: BoxDecoration(color: Palette.emerald, borderRadius: BorderRadius.circular(3))))))),
  ]);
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
