import 'package:supabase_flutter/supabase_flutter.dart';

const supabaseUrl = 'https://mtxsxvoteuguqgwhqifn.supabase.co';
const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

SupabaseClient? _client;
bool get hasSupabase => _client != null;

Future<void> initializeSupabase() async {
  if (supabaseAnonKey.isEmpty) return;
  try {
    await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
    _client = SupabaseClient(supabaseUrl, supabaseAnonKey);
  } catch (_) {
    _client = null;
  }
}

SupabaseClient? get supabaseClient => _client;
