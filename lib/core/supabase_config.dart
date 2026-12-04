import 'package:supabase_flutter/supabase_flutter.dart';

const supabaseUrl = 'https://mtxsxvoteuguqgwhqifn.supabase.co';
const supabaseAnonKey = String.fromEnvironment(
  'SUPABASE_ANON_KEY',
  defaultValue: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im10eHN4dm90ZXVndXFnd2hxaWZuIiwicm9sZSI6ImFub24iLCJpYXQiOjE3Njc1MjY5MjksImV4cCI6MjA4MzEwMjkyOX0.placeholder',
);

bool get hasSupabase => Supabase.instance.isInitialized;

Future<void> initializeSupabase() async {
  try {
    await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  } catch (_) {
    // Keep demo mode usable when the public project key has not been configured.
  }
}

SupabaseClient? get supabaseClient => hasSupabase ? Supabase.instance.client : null;
