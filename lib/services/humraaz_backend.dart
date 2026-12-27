import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase_config.dart';

String humraazErrorMessage(Object error) {
  if (error is AuthException) return error.message;
  if (error is PostgrestException) {
    final parts = [error.message, if (error.details != null && error.details.toString().isNotEmpty) error.details.toString(), if (error.hint != null && error.hint!.isNotEmpty) error.hint!];
    return parts.where((part) => part.trim().isNotEmpty).join('\n');
  }
  if (error is StorageException) return '${error.message}${error.statusCode == null ? '' : ' (HTTP ${error.statusCode})'}';
  final text = error.toString();
  if (text == '[object Object]' || text.trim().isEmpty) return 'The request failed without an error message. Check your connection and access, then retry.';
  return text;
}

class HumraazBackend extends ChangeNotifier {
  static final Map<String, ({String url, DateTime expiresAt})> _signedUrlCache = {};
  final Map<String, Map<String, dynamic>> _profileCache = {};
  StreamSubscription<AuthState>? _authSubscription;
  bool _hasRestoredSession = false;
  bool _explicitSignOut = false;

  bool get hasRestoredSession => _hasRestoredSession;

  SupabaseClient get _client {
    final client = supabaseClient;
    if (client == null) throw StateError('Supabase is not initialized. Check your internet connection and retry.');
    return client;
  }

  Future<void> initializeSessionPersistence() async {
    final client = _client;
    _hasRestoredSession = client.auth.currentSession != null || client.auth.currentUser != null;
    _authSubscription ??= client.auth.onAuthStateChange.listen((state) {
      if (state.session != null || client.auth.currentSession != null || client.auth.currentUser != null) {
        _hasRestoredSession = true;
      } else if (_explicitSignOut && state.event == AuthChangeEvent.signedOut) {
        _hasRestoredSession = false;
      }
      notifyListeners();
    });
    final id = client.auth.currentSession?.user.id ?? client.auth.currentUser?.id;
    if (id != null) {
      await _readProfileCache(id);
      _refreshProfileInBackground(id);
    }
  }

  Future<Map<String, dynamic>?> _readProfileCache(String id) async {
    final inMemory = _profileCache[id];
    if (inMemory != null) return inMemory;
    try {
      final value = (await SharedPreferences.getInstance()).getString('humraaz.profile.$id');
      if (value == null) return null;
      final decoded = jsonDecode(value);
      if (decoded is! Map) return null;
      final profile = Map<String, dynamic>.from(decoded);
      _profileCache[id] = profile;
      return profile;
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeProfileCache(String id, Map<String, dynamic> profile) async {
    _profileCache[id] = Map<String, dynamic>.from(profile);
    try {
      await (await SharedPreferences.getInstance()).setString('humraaz.profile.$id', jsonEncode(profile));
    } catch (_) {}
  }

  void _refreshProfileInBackground(String id) {
    unawaited(_refreshOwnProfile(id).then<void>((_) {}, onError: (Object error, StackTrace stack) {}));
  }

  Future<Map<String, dynamic>?> _refreshOwnProfile(String id) async {
    try {
      final row = await _client.from('member_profiles').select().eq('id', id).maybeSingle();
      if (row == null || (_client.auth.currentSession?.user.id ?? _client.auth.currentUser?.id) != id) return null;
      final profile = _flattenProfile(row);
      await _writeProfileCache(id, profile);
      return profile;
    } catch (error) {
      throw StateError('Could not read your member profile: ${humraazErrorMessage(error)}');
    }
  }

  Future<void> signOut() async {
    final client = _client;
    final id = client.auth.currentSession?.user.id ?? client.auth.currentUser?.id;
    _explicitSignOut = true;
    try {
      await client.auth.signOut();
      _hasRestoredSession = false;
      if (id != null) {
        _profileCache.remove(id);
        try {
          await (await SharedPreferences.getInstance()).remove('humraaz.profile.$id');
        } catch (_) {}
      }
      notifyListeners();
    } catch (_) {
      _hasRestoredSession = client.auth.currentSession != null || client.auth.currentUser != null;
      rethrow;
    } finally {
      _explicitSignOut = false;
    }
  }

  String get userId {
    final id = _client.auth.currentSession?.user.id ?? _client.auth.currentUser?.id;
    if (id == null) throw StateError('Sign in is required before saving a profile.');
    return id;
  }

  Future<User> _requireActiveUser() async {
    final client = _client;
    var session = client.auth.currentSession;
    if (session == null) throw StateError('Your sign-in session is missing. Sign in again before uploading or saving your profile.');
    if (session.expiresAt != null && session.expiresAt! <= DateTime.now().millisecondsSinceEpoch ~/ 1000 + 30) {
      try {
        session = (await client.auth.refreshSession()).session;
      } on AuthException catch (error) {
        throw StateError('Your session expired and could not be refreshed: ${error.message}. Sign in again, then retry.');
      }
    }
    if (session == null) throw StateError('Your sign-in session could not be refreshed. Sign in again, then retry.');
    return session.user;
  }

  Future<Map<String, dynamic>?> loadOwnProfile({bool refresh = false}) async {
    final id = userId;
    if (refresh) return _refreshOwnProfile(id);
    final cached = await _readProfileCache(id);
    if (cached != null) {
      _refreshProfileInBackground(id);
      return cached;
    }
    return _refreshOwnProfile(id);
  }

  Map<String, dynamic> _flattenProfile(Map<String, dynamic> row) {
    final data = row['profile_data'];
    return {
      ...row,
      if (data is Map) ...Map<String, dynamic>.from(data),
      'id': row['id'],
      'display_name': row['display_name'],
      'private_photos': data is Map && data['private_photos'] == true,
      'blur_photos': data is Map && data['private_photos'] == true,
      'photos': row['gallery_paths'] ?? const <String>[],
      'voiceSampleUrl': data is Map ? data['voice_sample_url'] : null,
    };
  }

  Future<void> saveProfile(Map<String, dynamic> values) async {
    final user = await _requireActiveUser();
    try {
      final existing = await _client.from('member_profiles').select('profile_data').eq('id', user.id).maybeSingle();
      final existingData = existing?['profile_data'];
      final data = <String, dynamic>{
        if (existingData is Map) ...Map<String, dynamic>.from(existingData),
        ...values,
      };
      final name = '${data['first_name'] ?? ''} ${data['last_name'] ?? ''}'.trim();
      await _client.from('member_profiles').upsert({
        'id': user.id,
        'email': user.email ?? '',
        'display_name': name.isEmpty ? '${data['full_name'] ?? user.userMetadata?['full_name'] ?? user.email ?? 'Humraaz member'}' : name,
        'profile_data': data,
        'photo_blurred': data['private_photos'] == true,
      });
      await _refreshOwnProfile(user.id);
    } catch (error) {
      throw StateError('Could not save your profile: ${humraazErrorMessage(error)} Check your profile fields and your authenticated member_profiles access, then retry.');
    }
  }

  Future<void> saveOnboardingProfile({required Map<String, dynamic> values, required List<XFile> photos, List<String> existingPhotoPaths = const [], XFile? selfie}) async {
    final user = await _requireActiveUser();
    final bucket = _client.storage.from('rishta-private-media');
    final uploadedPhotos = <String>[];
    for (var i = 0; i < photos.length; i++) {
      final path = '${user.id}/gallery/${DateTime.now().microsecondsSinceEpoch}_$i.jpg';
      try {
        await bucket.uploadBinary(path, await photos[i].readAsBytes(), fileOptions: const FileOptions(upsert: true, contentType: 'image/jpeg'));
      } on StorageException catch (error) {
        throw StateError('Gallery photo ${i + 1} upload failed: ${humraazErrorMessage(error)}. Check that the rishta-private-media bucket exists and the signed-in account can upload to its own folder, then retry.');
      } on FileSystemException catch (error) {
        throw StateError('Gallery photo ${i + 1} could not be read: ${error.message}. Select the photo again, then retry.');
      }
      uploadedPhotos.add(path);
    }
    String? selfiePath;
    if (selfie != null) {
      selfiePath = '${user.id}/selfie/${DateTime.now().microsecondsSinceEpoch}.jpg';
      try {
        await bucket.uploadBinary(selfiePath, await selfie.readAsBytes(), fileOptions: const FileOptions(upsert: true, contentType: 'image/jpeg'));
      } on StorageException catch (error) {
        throw StateError('Live selfie upload failed: ${humraazErrorMessage(error)}. Check that the rishta-private-media bucket exists and your signed-in account can upload to its own folder, then retry.');
      } on FileSystemException catch (error) {
        throw StateError('The captured selfie could not be read: ${error.message}. Capture it again, then retry.');
      }
    }
    values['onboardingComplete'] = true;
    values['profileVisible'] = true;
    await saveProfile(values);
    final galleryPaths = [...existingPhotoPaths, ...uploadedPhotos].take(6).toList();
    try {
      await _client.from('member_profiles').update({'gallery_paths': galleryPaths}).eq('id', user.id);
    } catch (error) {
      throw StateError('Photos uploaded, but their profile paths could not be saved: ${humraazErrorMessage(error)}. Check member_profiles update access, then retry.');
    }
    if (selfiePath != null) await submitLiveSelfie(user.id, selfiePath);
  }

  Future<void> submitLiveSelfie(String userId, String selfiePath) async {
    try {
      await _client.rpc('submit_live_selfie', params: {'new_selfie_path': selfiePath});
      return;
    } catch (rpcError) {
      try {
        await _client.from('member_profiles').update({'selfie_path': selfiePath, 'selfie_status': 'pending'}).eq('id', userId);
      } catch (memberProfilesError) {
        throw StateError('Selfie submission failed. RPC: ${humraazErrorMessage(rpcError)}. member_profiles fallback: ${humraazErrorMessage(memberProfilesError)}.');
      }
    }
  }

  Future<String> uploadChatMedia({required String threadId, required Uint8List bytes, required String mediaType, required String extension, required String contentType}) async {
    final id = userId;
    final path = '$id/chat/$threadId/${DateTime.now().microsecondsSinceEpoch}.$extension';
    await _client.storage.from('chat-media').uploadBinary(path, bytes, fileOptions: FileOptions(upsert: true, contentType: contentType));
    await _client.from('chat_messages').insert({'thread_id': threadId, 'sender_id': id, 'body': mediaType == 'image' ? 'Photo' : 'Voice note', 'media_url': path, 'media_type': mediaType});
    return path;
  }

  Future<String> resolveStorageUrl(String bucketName, String path) async {
    final uri = Uri.tryParse(path);
    if (uri?.hasScheme == true) return path;
    final objectPath = path.startsWith('$bucketName/') ? path.substring(bucketName.length + 1) : path;
    final key = '$bucketName/$objectPath';
    final cached = _signedUrlCache[key];
    if (cached != null && cached.expiresAt.isAfter(DateTime.now().add(const Duration(minutes: 2)))) return cached.url;
    final url = await _client.storage.from(bucketName).createSignedUrl(objectPath, 3600);
    _signedUrlCache[key] = (url: url, expiresAt: DateTime.now().add(const Duration(minutes: 55)));
    return url;
  }

  Future<dynamic> synthesizeVoice({required String text, required String gender, required String profileId, required double pitch, required double rate}) async {
    final response = await _client.functions.invoke('tts-voice', body: {'text': text, 'gender': gender, 'profile_id': profileId, 'pitch': pitch, 'rate': rate});
    return response.data;
  }

  Future<String?> loadVoiceGender(String profileId) async {
    final rows = await _client.rpc('list_verified_members');
    for (final row in List<Map<String, dynamic>>.from(rows)) {
      if ('${row['member_id']}' == profileId) return '${row['gender'] ?? ''}'.toLowerCase();
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> discoverProfiles({required String gender}) async {
    try {
      final normalizedGender = gender.trim().toLowerCase();
      if (normalizedGender != 'male' && normalizedGender != 'female') {
        throw StateError('Choose a gender before discovering members.');
      }
      final result = await _client.rpc('discover_member_profiles');
      final rows = List<Map<String, dynamic>>.from(result)
          .map(_flattenProfile)
          .where((row) => row['id'] != userId &&
              '${row['gender'] ?? ''}'.trim().toLowerCase() == normalizedGender &&
              row['is_active'] != false)
          .toList();
      final verifiedMetadata = <String, Map<String, dynamic>>{};
      try {
        final verifiedResult = await _client.rpc('list_verified_members_for_gender', params: {'p_gender': normalizedGender});
        for (final row in List<Map<String, dynamic>>.from(verifiedResult)) {
          if ('${row['gender'] ?? ''}'.trim().toLowerCase() == normalizedGender) {
            verifiedMetadata['${row['member_id']}'] = row;
          }
        }
      } catch (error) {
        debugPrint('Discover verification metadata unavailable: ${humraazErrorMessage(error)}');
      }
      return await Future.wait(rows.map((row) async {
        final metadata = verifiedMetadata['${row['id']}'];
        final data = row['profile_data'];
        final explicitPrivacy = metadata?['private_photos'] ??
            (data is Map ? data['private_photos'] : null);
        final privatePhotos = explicitPrivacy is bool ? explicitPrivacy : row['photo_blurred'] == true;
        final photos = row['photos'];
        String? photoUrl = row['photo_url'] as String? ?? row['avatar_url'] as String?;
        if (!privatePhotos && photos is List && photos.isNotEmpty && photos.first is String) {
          try {
            photoUrl = await resolveStorageUrl('rishta-private-media', photos.first as String);
          } catch (error, stack) {
            debugPrint('Discover photo unavailable for ${row['id']}: ${humraazErrorMessage(error)}\n$stack');
          }
        }
        final voice = [row['voice_sample_url'], metadata?['voice_sample_url'], row['voice_intro_path'], row['voiceIntroPath'], metadata?['voice_intro_path']]
            .whereType<String>().map((value) => value.trim()).where((value) => value.isNotEmpty).firstOrNull;
        return {
          ...row,
          'gender': '${row['gender'] ?? ''}'.trim().toLowerCase(),
          'verified': metadata?['is_verified'] == true || row['is_verified'] == true || row['verified'] == true ||
              '${row['selfie_status'] ?? ''}'.trim().toLowerCase() == 'verified',
          'private_photos': privatePhotos,
          'blur_photos': privatePhotos,
          'photo_url': photoUrl,
          'voice_sample_url': voice,
        };
      }));
    } catch (error, stack) {
      debugPrint('Discover query failed: ${humraazErrorMessage(error)}\n$stack');
      throw StateError('Could not load discoverable profiles: ${humraazErrorMessage(error)}');
    }
  }

  Future<List<Map<String, dynamic>>> _addSignedPhotoUrls(List<Map<String, dynamic>> rows) async {
    Set<String> matchedIds;
    try {
      matchedIds = await loadMatchedProfileIds();
    } catch (_) {
      matchedIds = <String>{};
    }
    final bucket = _client.storage.from('rishta-private-media');
    return Future.wait(rows.map((row) async {
      final id = '${row['id'] ?? ''}';
      row['matched'] = matchedIds.contains(id);
      final photos = row['photos'];
      final canView = row['blur_photos'] != true || row['matched'] == true;
      if (canView && photos is List && photos.isNotEmpty && photos.first is String) {
        row['photo_url'] = await bucket.createSignedUrl('${photos.first}', 3600);
      }
      return row;
    }));
  }

  Future<bool> consumeFreeCompliment() async => (await _client.rpc('consume_free_compliment')) == true;

  Future<bool> addLike(String likedUserId) async {
    await _client.from('likes').upsert({'user_id': userId, 'liked_user_id': likedUserId}, onConflict: 'user_id,liked_user_id');
    final mutual = await _client.from('likes').select('id').eq('user_id', likedUserId).eq('liked_user_id', userId).maybeSingle();
    return mutual != null;
  }

  Future<List<Map<String, dynamic>>> loadLikes() async => List<Map<String, dynamic>>.from(await _client.from('likes').select().eq('user_id', userId));
  Future<List<Map<String, dynamic>>> loadReceivedLikes() async => List<Map<String, dynamic>>.from(await _client.from('likes').select().eq('liked_user_id', userId));

  Future<List<Map<String, dynamic>>> loadProfilesByIds(List<String> ids) async {
    if (ids.isEmpty) return [];
    final rows = await _client.rpc('connected_member_profiles', params: {'p_profile_ids': ids});
    return _addSignedPhotoUrls(List<Map<String, dynamic>>.from(rows).map(_flattenProfile).toList());
  }

  Future<void> removeLike(String likedUserId) async { await _client.from('likes').delete().eq('user_id', userId).eq('liked_user_id', likedUserId); }
  Future<List<Map<String, dynamic>>> loadBlockedUsers() async => List<Map<String, dynamic>>.from(await _client.from('blocked_users').select().eq('user_id', userId));
  Future<void> unblockUser(String blockedUserId) async { await _client.from('blocked_users').delete().eq('user_id', userId).eq('blocked_user_id', blockedUserId); }
  Future<void> blockUser(String blockedUserId) async { await _client.from('blocked_users').upsert({'user_id': userId, 'blocked_user_id': blockedUserId}, onConflict: 'user_id,blocked_user_id'); }
  Future<void> reportUser(String reportedUserId, String reason) async { await _client.from('user_reports').insert({'reporter_id': userId, 'reported_user_id': reportedUserId, 'reason': reason}); }

  Future<List<Map<String, dynamic>>> loadMatches() async {
    final sent = await _client.from('likes').select().eq('user_id', userId);
    final mutual = <Map<String, dynamic>>[];
    for (final row in sent) {
      final otherId = '${row['liked_user_id']}';
      final reciprocal = await _client.from('likes').select('id').eq('user_id', otherId).eq('liked_user_id', userId).maybeSingle();
      if (reciprocal != null) mutual.add({'user_id': userId, 'matched_user_id': otherId});
    }
    return mutual;
  }

  Future<Set<String>> loadMatchedProfileIds() async => (await loadMatches()).map((row) => '${row['matched_user_id']}').toSet();

  Future<List<Map<String, dynamic>>> loadThreads() async {
    final id = userId;
    final rows = await _client.from('chat_threads').select().or('member_id.eq.$id,target_profile_id.eq.$id');
    final threads = List<Map<String, dynamic>>.from(rows);
    final otherIds = threads.map((row) => '${row['member_id'] == id ? row['target_profile_id'] : row['member_id']}').toSet().toList();
    final profiles = await loadProfilesByIds(otherIds);
    final byId = {for (final profile in profiles) '${profile['id']}': profile};
    for (final thread in threads) {
      final otherId = '${thread['member_id'] == id ? thread['target_profile_id'] : thread['member_id']}';
      final profile = byId[otherId];
      thread['other_user_id'] = otherId;
      thread['other_user_name'] = profile?['display_name'] ?? profile?['first_name'] ?? 'Your match';
      thread['other_user_gender'] = profile?['gender'] ?? '';
      thread['photo_url'] = profile?['photo_url'] ?? profile?['avatar_url'] ?? '';
      thread['other_user_voice_sample_url'] = profile?['voiceSampleUrl'] ?? profile?['voice_sample_url'] ?? '';
      final latest = await _client.from('chat_messages').select('body,created_at,read_at,delivered_at,sender_id').eq('thread_id', thread['id']).order('created_at', ascending: false).limit(1);
      if (latest.isNotEmpty) {
        thread['last_message'] = latest.first['body'];
        thread['last_message_at'] = latest.first['created_at'];
        thread['last_message_sender_id'] = latest.first['sender_id'];
        thread['last_message_read_at'] = latest.first['read_at'];
        thread['last_message_delivered_at'] = latest.first['delivered_at'];
      }
    }
    threads.sort((a, b) => DateTime.tryParse('${b['last_message_at'] ?? b['created_at']}')?.compareTo(DateTime.tryParse('${a['last_message_at'] ?? a['created_at']}') ?? DateTime.fromMillisecondsSinceEpoch(0)) ?? 0);
    return threads;
  }

  Future<Map<String, dynamic>> loadChatProfile(String profileId) async {
    final profiles = await loadProfilesByIds([profileId]);
    if (profiles.isEmpty) return {'name': 'Your match'};
    final profile = profiles.first;
    final birth = DateTime.tryParse('${profile['date_of_birth'] ?? profile['profile_data']?['date_of_birth'] ?? ''}');
    final calculatedAge = birth == null ? null : DateTime.now().year - birth.year - (DateTime.now().month < birth.month || (DateTime.now().month == birth.month && DateTime.now().day < birth.day) ? 1 : 0);
    return {
      'name': profile['display_name'] ?? profile['first_name'] ?? 'Your match',
      'age': profile['age'] ?? profile['profile_data']?['age'] ?? calculatedAge,
      'city': profile['city'] ?? profile['profile_data']?['city'],
      'profession': profile['profession'] ?? profile['profile_data']?['profession'],
      'education': profile['education'] ?? profile['profile_data']?['education'],
      'bio': profile['bio'] ?? profile['about'] ?? profile['profile_data']?['bio'] ?? profile['profile_data']?['about'],
      'sect': profile['sect'] ?? profile['profile_data']?['sect'],
      'gender': profile['gender'] ?? profile['profile_data']?['gender'],
    };
  }

  Future<String> humraazChatReply({required String message, required List<Map<String, dynamic>> history, required Map<String, dynamic> recipientProfile}) async {
    final data = await _client.functions.invoke('humraaz-chat', body: {
      'message': message,
      'history': history,
      'profile': recipientProfile,
    });
    if (data.data is Map && data.data['reply'] is String) return data.data['reply'] as String;
    throw StateError('The Humraaz chat service returned an invalid response.');
  }

  Future<String> getOrCreateThread(String targetUserId) async => '${await _client.rpc('start_peer_chat', params: {'target_user_id': targetUserId})}';
  Future<void> sendMessage({required String threadId, required String content}) async { await _client.from('chat_messages').insert({'thread_id': threadId, 'sender_id': userId, 'body': content}); }
  Future<void> sendBotReply({required String threadId, required String content}) async { await _client.from('chat_messages').insert({'thread_id': threadId, 'sender_id': null, 'is_bot': true, 'body': content}); }
  Stream<List<Map<String, dynamic>>> watchMessages(String threadId) => _client.from('chat_messages').stream(primaryKey: ['id']).eq('thread_id', threadId).map((rows) => List<Map<String, dynamic>>.from(rows));
  Future<dynamic> invoke(String function, Map<String, dynamic> body) async => (await _client.functions.invoke(function, body: body)).data;
  Future<void> deleteOwnAccount() async { await _client.functions.invoke('delete-own-account'); }
}

final humraazBackend = HumraazBackend();
