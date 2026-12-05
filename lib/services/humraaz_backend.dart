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
    if (id == null) throw StateError('Sign in is required.');
    return id;
  }

  Future<Map<String, dynamic>?> loadOwnProfile() async => await _client
      .from('profiles').select().eq('id', userId).maybeSingle();

  Future<void> saveProfile(Map<String, dynamic> values) async {
    await _client.from('profiles').upsert({'id': userId, ...values});
  }

  Future<List<Map<String, dynamic>>> discoverProfiles({required String oppositeGender}) async {
    final rows = await _client.from('profiles').select().eq('gender', oppositeGender).neq('id', userId);
    return List<Map<String, dynamic>>.from(rows);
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
    final rows = await _client.from('profiles').select().inFilter('id', ids);
    return List<Map<String, dynamic>>.from(rows);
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
    return rows.expand((row) => row.values
        .where((value) => value is String && value != userId)
        .map((value) => '$value')).toSet();
  }

  Future<List<Map<String, dynamic>>> loadThreads() async {
    final rows = await _client.from('chat_threads').select();
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> sendMessage({required String threadId, required String content}) async {
    await _client.from('chat_messages').insert({'thread_id': threadId, 'sender_id': userId, 'content': content});
  }

  Stream<List<Map<String, dynamic>>> watchMessages(String threadId) => _client
      .from('chat_messages').stream(primaryKey: ['id']).eq('thread_id', threadId)
      .map((rows) => List<Map<String, dynamic>>.from(rows));

  Future<dynamic> invoke(String function, Map<String, dynamic> body) async =>
      (await _client.functions.invoke(function, body: body)).data;

  Future<void> deleteOwnAccount() async {
    await _client.functions.invoke('delete-own-account');
  }
}

final humraazBackend = HumraazBackend();
