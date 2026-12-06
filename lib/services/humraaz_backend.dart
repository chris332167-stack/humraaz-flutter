import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase_config.dart';

class HumraazBackend {
  SupabaseClient get _client {
    final client = supabaseClient;
    if (client == null) throw StateError('Supabase is not initialized.');
    return client;
  }

  String get userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('Sign in is required before saving a profile.');
    return id;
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
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Your session expired. Sign in again before saving your profile.');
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
      'display_name': name.isEmpty ? '${user.userMetadata?['full_name'] ?? user.email ?? 'Humraaz member'}' : name,
      'profile_data': data,
      'photo_blurred': values['blur_photos'] ?? existing?['photo_blurred'] ?? true,
    });
  }

  Future<void> saveOnboardingProfile({
    required Map<String, dynamic> values,
    required List<XFile> photos,
    XFile? selfie,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Sign in before uploading photos or saving your profile.');
    await saveProfile(values);
    final bucket = _client.storage.from('rishta-private-media');
    final uploadedPhotos = <String>[];
    for (var i = 0; i < photos.length; i++) {
      final path = '${user.id}/gallery/${DateTime.now().microsecondsSinceEpoch}_$i.jpg';
      await bucket.uploadBinary(path, await photos[i].readAsBytes(), fileOptions: const FileOptions(upsert: true, contentType: 'image/jpeg'));
      uploadedPhotos.add(path);
    }
    String? selfiePath;
    if (selfie != null) {
      selfiePath = '${user.id}/selfie/${DateTime.now().microsecondsSinceEpoch}.jpg';
      await bucket.uploadBinary(selfiePath, await selfie.readAsBytes(), fileOptions: const FileOptions(upsert: true, contentType: 'image/jpeg'));
    }
    if (uploadedPhotos.isNotEmpty || selfiePath != null) {
      await _client.from('member_profiles').update({
        if (uploadedPhotos.isNotEmpty) 'gallery_paths': uploadedPhotos,
        if (selfiePath != null) 'selfie_path': selfiePath,
        if (selfiePath != null) 'selfie_status': 'Selfie Pending Verification',
      }).eq('id', user.id);
    }
  }

  Future<List<Map<String, dynamic>>> discoverProfiles({required String oppositeGender}) async {
    final rows = await _client.from('member_profiles').select().neq('id', userId);
    final profiles = rows.map((row) => _flattenProfile(row)).where((row) => '${row['gender'] ?? ''}'.toLowerCase() == oppositeGender).toList();
    return _addSignedPhotoUrls(profiles);
  }

  Future<List<Map<String, dynamic>>> _addSignedPhotoUrls(List<Map<String, dynamic>> rows) async {
    final bucket = _client.storage.from('rishta-private-media');
    return Future.wait(rows.map((row) async {
      final photos = row['photos'];
      if (photos is List && photos.isNotEmpty && photos.first is String) {
        try {
          row['photo_url'] = await bucket.createSignedUrl('${photos.first}', 3600);
        } catch (_) {}
      }
      return row;
    }));
  }

  Future<bool> addLike(String likedUserId) async {
    await _client.from('likes').insert({'user_id': userId, 'liked_user_id': likedUserId});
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
    final rows = await _client.from('member_profiles').select().inFilter('id', ids);
    return _addSignedPhotoUrls(rows.map((row) => _flattenProfile(row)).toList());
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
    await _client.from('blocked_users').insert({'user_id': userId, 'blocked_user_id': blockedUserId});
  }

  Future<List<Map<String, dynamic>>> loadMatches() async {
    final rows = await _client.from('matches').select();
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<Set<String>> loadMatchedProfileIds() async {
    final rows = await loadMatches();
    return rows.expand((row) => row.values.where((value) => value is String && value != userId).map((value) => '$value')).toSet();
  }

  Future<List<Map<String, dynamic>>> loadThreads() async {
    final rows = await _client.from('chat_threads').select();
    return List<Map<String, dynamic>>.from(rows);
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
