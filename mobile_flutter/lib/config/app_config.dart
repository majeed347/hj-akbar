class AppConfig {
  /// Override at build/run time via --dart-define=API_BASE_URL=https://.../api
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://majeed.pythonanywhere.com/api',
  );

  static const bool requireHttpsInRelease = bool.fromEnvironment(
    'REQUIRE_HTTPS',
    defaultValue: true,
  );
}
