import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiConfig {
  static const _baseUrlKey = 'api_base_url';

  /// Flip to `false` when building for live production server (`nexplayuk.com`).
  static const bool useLocalMode = false;

  static const String productionBaseUrl = 'https://nexplayuk.com/api';
  static String get localBaseUrl =>
      kIsWeb ? 'http://127.0.0.1:8000/api' : 'http://10.0.2.2:8000/api';

  static String get defaultBaseUrl =>
      useLocalMode ? localBaseUrl : productionBaseUrl;

  static Future<String> getBaseUrl() async {
    if (useLocalMode) {
      return localBaseUrl;
    }
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_baseUrlKey);
    if (saved != null && saved.trim().isNotEmpty) {
      return saved.trim().replaceAll(RegExp(r'/+$'), '');
    }
    return defaultBaseUrl;
  }

  static Future<void> setBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    final cleaned = url.trim().replaceAll(RegExp(r'/+$'), '');
    await prefs.setString(_baseUrlKey, cleaned);
  }
}
