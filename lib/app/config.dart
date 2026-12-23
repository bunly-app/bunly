class AppConfig {
  const AppConfig({
    this.connected = false,
    this.supabaseUrl = '',
    this.supabaseAnonKey = '',
    this.enableCloudAnalysis = false,
    this.enableSyncLearning = false,
  });

  factory AppConfig.fromEnvironment() => AppConfig.parse(
    mode: const String.fromEnvironment('APP_MODE', defaultValue: 'demo'),
    url: const String.fromEnvironment('SUPABASE_URL'),
    key: const String.fromEnvironment('SUPABASE_ANON_KEY'),
    enableCloudAnalysis: const bool.fromEnvironment(
      'BUNLY_ENABLE_CLOUD_ANALYSIS',
      defaultValue: false,
    ),
    enableSyncLearning: const bool.fromEnvironment(
      'BUNLY_SYNC_LEARNING',
      defaultValue: false,
    ),
  );

  factory AppConfig.parse({
    required String mode,
    String url = '',
    String key = '',
    bool enableCloudAnalysis = false,
    bool enableSyncLearning = false,
  }) {
    if (mode != 'demo' && mode != 'connected') {
      throw ArgumentError('APP_MODE must be demo or connected');
    }
    if (mode == 'connected') {
      final uri = Uri.tryParse(url);
      if (uri == null ||
          !['http', 'https'].contains(uri.scheme) ||
          uri.host.isEmpty ||
          key.isEmpty ||
          key.startsWith('REPLACE_')) {
        throw ArgumentError('Connected mode requires a URL and client key');
      }
    }
    final isConnected = mode == 'connected';
    return AppConfig(
      connected: isConnected,
      supabaseUrl: url,
      supabaseAnonKey: key,
      enableCloudAnalysis: isConnected && enableCloudAnalysis,
      enableSyncLearning: isConnected && enableSyncLearning,
    );
  }

  final bool connected;
  final bool enableCloudAnalysis;
  final bool enableSyncLearning;
  // Auth and public catalog access never imply consent to upload study data
  // or send learner sentences to cloud AI; both require explicit opt-in flags.
  bool get syncLearning => connected && enableSyncLearning;
  bool get cloudAnalysisEnabled => connected && enableCloudAnalysis;
  final String supabaseUrl;
  final String supabaseAnonKey;
  String get namespace => connected ? 'supabase:$supabaseUrl' : 'demo';
}
