import 'package:supabase_flutter/supabase_flutter.dart';

const supabaseUrl = 'https://hnfrnxxyvyfzanydqpsa.supabase.co';
const supabaseAnonKey = String.fromEnvironment(
  'SUPABASE_ANON_KEY',
  defaultValue: 'sb_publishable_kJyAdl4tZsFIu9RuhpLvgQ_S75aMPRK',
);

SupabaseClient? _client;
bool get hasSupabase => _client != null;

Future<void> initializeSupabase() async {
  try {
    await Supabase.initialize(
      url: supabaseUrl,
      anonKey: supabaseAnonKey,
      authOptions: const FlutterAuthClientOptions(autoRefreshToken: true),
    );
    _client = Supabase.instance.client;
  } catch (_) {
    _client = null;
  }
}

SupabaseClient? get supabaseClient => _client;
