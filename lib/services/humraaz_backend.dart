import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase_config.dart';

class HumraazBackend {
  SupabaseClient get _client {
    final client = supabaseClient;
    if (client == null) throw StateError('Supabase is not initialized. Check the network connection and restart the app.');
    return client;
  }

  String get userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('Sign in is required before saving a profile.');
    return id;
  }

  Future<User> _requireActiveUser() async {
    final client = _client;
    var session = client.auth.currentSession;
    if (session == null) {
      throw StateError('Your sign-in session is missing. Sign in again before uploading photos or saving your profile.');
    }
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

  Future<Map<String, dynamic>?> loadOwnProfile() async {
    final row = await _client.from('member_profiles').select().eq('id', userId).maybeSingle();
    return row == null ? null : _flattenProfile(row);
  }

  Map<String, dynamic> _flattenProfile(Map<String, dynamic> row) {
    final data = row['profile_data'];
    return {
      ...row,
      if (data is Map) ...Map<String, dynamic>.from(data),
      'id': row['id'],
      'display_name': row['display_name'],
      'blur_photos': row['photo_blurred'] == true,
      'photos': row['gallery_paths'] ?? const <String>[],
    };
  }

  Future<void> saveProfile(Map<String, dynamic> values) async {
    final user = await _requireActiveUser();
    final existing = await _client.from('member_profiles').select('profile_data,photo_blurred').eq('id', user.id).maybeSingle();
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
      'photo_blurred': values['blur_photos'] ?? existing?['photo_blurred'] ?? true,
    });
  }

  Future<void> saveOnboardingProfile({
    required Map<String, dynamic> values,
    required List<XFile> photos,
    XFile? selfie,
  }) async {
    final user = await _requireActiveUser();
    final bucket = _client.storage.from('rishta-private-media');
    final uploadedPhotos = <String>[];
    for (var i = 0; i < photos.length; i++) {
      final path = '${user.id}/gallery/${DateTime.now().microsecondsSinceEpoch}_$i.jpg';
      try {
        await bucket.uploadBinary(path, await photos[i].readAsBytes(), fileOptions: const FileOptions(upsert: true, contentType: 'image/jpeg'));
      } on StorageException catch (error) {
        throw StateError('Gallery photo ${i + 1} could not be uploaded: ${error.message}${error.statusCode == null ? '' : ' (HTTP ${error.statusCode})'}. Check that rishta-private-media exists, the signed-in user has upload access, and the image is readable; then tap Retry.');
      }
      uploadedPhotos.add(path);
    }
    String? selfiePath;
    if (selfie != null) {
      selfiePath = '${user.id}/selfie/${DateTime.now().microsecondsSinceEpoch}.jpg';
      try {
        await bucket.uploadBinary(selfiePath, await selfie.readAsBytes(), fileOptions: const FileOptions(upsert: true, contentType: 'image/jpeg'));
      } on StorageException catch (error) {
        throw StateError('Selfie upload failed: ${error.message}${error.statusCode == null ? '' : ' (HTTP ${error.statusCode})'}. Check that rishta-private-media exists and your signed-in account has upload access; then tap Retry.');
      }
    }
    await saveProfile(values);
    if (uploadedPhotos.isNotEmpty || selfiePath != null) {
      await _client.from('member_profiles').update({
        if (uploadedPhotos.isNotEmpty) 'gallery_paths': uploadedPhotos,
        if (selfiePath != null) 'selfie_path': selfiePath,
        if (selfiePath != null) 'selfie_status': 'Selfie Pending Verification',
      }).eq('id', user.id);
    }
  }

  Future<List<Map<String, dynamic>>> discoverProfiles({required String oppositeGender}) async {
    final rows = await _client.rpc('discover_member_profiles');
    final profiles = List<Map<String, dynamic>>.from(rows)
        .map((row) => _flattenProfile(row))
        .where((row) => '${row['gender'] ?? ''}'.toLowerCase() == oppositeGender)
        .toList();
    return _addSignedPhotoUrls(profiles);
  }

  Future<List<Map<String, dynamic>>> _addSignedPhotoUrls(List<Map<String, dynamic>> rows) async {
    final matchedIds = await loadMatchedProfileIds();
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

  Future<bool> addLike(String likedUserId) async {
    await _client.from('likes').upsert({'user_id': userId, 'liked_user_id': likedUserId}, onConflict: 'user_id,liked_user_id');
    final mutual = await _client.from('likes').select('id').eq('user_id', likedUserId).eq('liked_user_id', userId).maybeSingle();
    return mutual != null;
  }

  Future<List<Map<String, dynamic>>> loadLikes() async {
    final rows = await _client.from('likes').select().eq('user_id', userId);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> loadReceivedLikes() async {
    final rows = await _client.from('likes').select().eq('liked_user_id', userId);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> loadProfilesByIds(List<String> ids) async {
    if (ids.isEmpty) return [];
    final rows = await _client.rpc('connected_member_profiles', params: {'p_profile_ids': ids});
    return _addSignedPhotoUrls(List<Map<String, dynamic>>.from(rows).map((row) => _flattenProfile(row)).toList());
  }

  Future<void> removeLike(String likedUserId) async {
    await _client.from('likes').delete().eq('user_id', userId).eq('liked_user_id', likedUserId);
  }

  Future<List<Map<String, dynamic>>> loadBlockedUsers() async {
    final rows = await _client.from('blocked_users').select().eq('user_id', userId);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> unblockUser(String blockedUserId) async {
    await _client.from('blocked_users').delete().eq('user_id', userId).eq('blocked_user_id', blockedUserId);
  }

  Future<void> blockUser(String blockedUserId) async {
    await _client.from('blocked_users').upsert({'user_id': userId, 'blocked_user_id': blockedUserId}, onConflict: 'user_id,blocked_user_id');
  }

  Future<void> reportUser(String reportedUserId, String reason) async {
    await _client.from('user_reports').insert({'reporter_id': userId, 'reported_user_id': reportedUserId, 'reason': reason});
  }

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

  Future<Set<String>> loadMatchedProfileIds() async {
    final rows = await loadMatches();
    return rows.map((row) => '${row['matched_user_id']}').toSet();
  }

  Future<List<Map<String, dynamic>>> loadThreads() async {
    final id = userId;
    final rows = await _client.from('chat_threads').select().or('member_id.eq.$id,target_profile_id.eq.$id').order('created_at', ascending: false);
    final threads = List<Map<String, dynamic>>.from(rows);
    final otherIds = threads.map((row) => '${row['member_id'] == id ? row['target_profile_id'] : row['member_id']}').toSet().toList();
    final profiles = await loadProfilesByIds(otherIds);
    final byId = {for (final profile in profiles) '${profile['id']}': profile};
    for (final thread in threads) {
      final otherId = '${thread['member_id'] == id ? thread['target_profile_id'] : thread['member_id']}';
      final profile = byId[otherId];
      thread['other_user_id'] = otherId;
      thread['other_user_name'] = profile?['display_name'] ?? profile?['first_name'] ?? 'Your match';
      thread['photo_url'] = profile?['photo_url'] ?? profile?['avatar_url'] ?? '';
      final messages = await _client.from('chat_messages').select('body,created_at').eq('thread_id', thread['id']).order('created_at', ascending: false).limit(1);
      if (messages.isNotEmpty) thread['last_message'] = messages.first['body'];
    }
    return threads;
  }

  Future<String> getOrCreateThread(String targetUserId) async {
    final id = userId;
    final existing = await _client.from('chat_threads').select('id').or('and(member_id.eq.$id,target_profile_id.eq.$targetUserId),and(member_id.eq.$targetUserId,target_profile_id.eq.$id)').limit(1).maybeSingle();
    if (existing != null) return '${existing['id']}';
    final created = await _client.from('chat_threads').insert({'member_id': id, 'target_profile_id': targetUserId}).select('id').single();
    return '${created['id']}';
  }

  Future<void> sendMessage({required String threadId, required String content}) async {
    await _client.from('chat_messages').insert({'thread_id': threadId, 'sender_id': userId, 'body': content});
  }

  Stream<List<Map<String, dynamic>>> watchMessages(String threadId) => _client
      .from('chat_messages').stream(primaryKey: ['id']).eq('thread_id', threadId)
      .map((rows) => List<Map<String, dynamic>>.from(rows));

  Future<dynamic> invoke(String function, Map<String, dynamic> body) async => (await _client.functions.invoke(function, body: body)).data;

  Future<void> deleteOwnAccount() async {
    await _client.functions.invoke('delete-own-account');
  }
}

final humraazBackend = HumraazBackend();
