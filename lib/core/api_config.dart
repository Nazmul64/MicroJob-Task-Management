class ApiConfig {
  static const String productionBaseUrl = 'https://nexplayuk.com/api';

  static String get defaultBaseUrl => productionBaseUrl;

  static Future<String> getBaseUrl() async => productionBaseUrl;

  static Future<void> setBaseUrl(String url) async {
    // Locked to live production server (https://nexplayuk.com/api)
  }
}
