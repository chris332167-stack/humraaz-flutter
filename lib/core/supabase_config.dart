import 'package:supabase_flutter/supabase_flutter.dart';

const supabaseUrl = 'https://mtxsxvoteuguqgwhqifn.supabase.co';
const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

bool get hasSupabase => Supabase.instance.isInitialized;

Future<void> initializeSupabase() async {
  if (supabaseAnonKey.isEmpty) return;
  try {
    await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  } catch (_) {
    // Keep preview mode available when the backend cannot be initialized.
  }
}

SupabaseClient? get supabaseClient => hasSupabase ? Supabase.instance.client : null;
