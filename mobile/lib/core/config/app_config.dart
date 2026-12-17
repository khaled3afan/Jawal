class AppConfig {
  AppConfig._();
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL', defaultValue: 'https://xcgyliicitfyersrkgza.supabase.co');
  // Supabase publishable key: public client key, not a service_role secret.
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: 'sb_publishable_SXHHGEXZDqNHqTb84ucwq_IPCn-GwB');
  static bool get hasSupabaseConfig => supabaseAnonKey.isNotEmpty;
}
