class AppConfig {
  AppConfig._();

  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://xcgyliicitfyersrkgza.supabase.co',
  );

  // Public anon/publishable key only. Never pass a service_role key to the app.
  static const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  static bool get hasSupabaseConfig => supabaseAnonKey.isNotEmpty;
}
