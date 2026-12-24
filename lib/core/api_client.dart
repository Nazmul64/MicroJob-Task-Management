import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'api_config.dart';

/// Platform-agnostic file payload (works on Android, iOS, and Flutter Web without dart:io).
class UploadFile {
  final String name;
  final Uint8List bytes;

  const UploadFile({required this.name, required this.bytes});
}

class ApiException implements Exception {
  final String message;
  final int statusCode;

  ApiException(this.message, this.statusCode);

  @override
  String toString() => message;
}

class _CacheEntry {
  final Map<String, dynamic> data;
  final DateTime fetchedAt;
  _CacheEntry(this.data, this.fetchedAt);
}

class ApiClient {
  static const _tokenKey = 'sanctum_auth_token';

  // Single persistent HTTP client keeps TCP/TLS connections alive across calls
  static final http.Client _client = http.Client();

  // Lightweight in-memory GET cache for instant (0ms) screen transitions
  static final Map<String, _CacheEntry> _getCache = {};
  static String? _cachedToken;

  static Future<String?> getToken() async {
    if (_cachedToken != null && _cachedToken!.isNotEmpty) {
      return _cachedToken;
    }
    final prefs = await SharedPreferences.getInstance();
    _cachedToken = prefs.getString(_tokenKey);
    return _cachedToken;
  }

  static Future<void> saveToken(String token) async {
    _cachedToken = token;
    _getCache.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
  }

  static Future<void> clearToken() async {
    _cachedToken = null;
    _getCache.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
  }

  static void invalidateCache([String? pathPrefix]) {
    if (pathPrefix == null) {
      _getCache.clear();
      return;
    }
    _getCache.removeWhere((k, _) => k.startsWith(pathPrefix));
  }

  static Future<Map<String, String>> _headers({bool withAuth = true}) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
    if (withAuth) {
      final token = await getToken();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  static Future<Map<String, dynamic>> get(
    String path, {
    bool withAuth = true,
    Duration? cacheTtl,
  }) async {
    final ttl = cacheTtl ?? (withAuth ? const Duration(seconds: 20) : const Duration(seconds: 120));
    final cached = _getCache[path];
    if (cached != null && DateTime.now().difference(cached.fetchedAt) < ttl) {
      return cached.data;
    }

    final baseUrl = await ApiConfig.getBaseUrl();
    final response = await _client.get(
      Uri.parse('$baseUrl$path'),
      headers: await _headers(withAuth: withAuth),
    );
    final decoded = _decode(response);
    _getCache[path] = _CacheEntry(decoded, DateTime.now());
    return decoded;
  }

  static Future<Map<String, dynamic>> post(
    String path,
    Map<String, dynamic> body, {
    bool withAuth = true,
  }) async {
    final baseUrl = await ApiConfig.getBaseUrl();
    final response = await _client.post(
      Uri.parse('$baseUrl$path'),
      headers: await _headers(withAuth: withAuth),
      body: jsonEncode(body),
    );
    final decoded = _decode(response);
    _getCache.clear();
    return decoded;
  }

  static Future<Map<String, dynamic>> put(
    String path,
    Map<String, dynamic> body, {
    bool withAuth = true,
  }) async {
    final baseUrl = await ApiConfig.getBaseUrl();
    final response = await _client.put(
      Uri.parse('$baseUrl$path'),
      headers: await _headers(withAuth: withAuth),
      body: jsonEncode(body),
    );
    final decoded = _decode(response);
    _getCache.clear();
    return decoded;
  }

  static Future<Map<String, dynamic>> delete(
    String path, {
    bool withAuth = true,
  }) async {
    final baseUrl = await ApiConfig.getBaseUrl();
    final response = await _client.delete(
      Uri.parse('$baseUrl$path'),
      headers: await _headers(withAuth: withAuth),
    );
    final decoded = _decode(response);
    _getCache.clear();
    return decoded;
  }

  static Future<Map<String, dynamic>> postMultipart(
    String path, {
    Map<String, String>? fields,
    List<UploadFile>? files,
    String fileFieldName = 'evidences[]',
    Map<String, UploadFile>? extraFiles,
  }) async {
    final baseUrl = await ApiConfig.getBaseUrl();
    final token = await getToken();
    final request = http.MultipartRequest('POST', Uri.parse('$baseUrl$path'));
    request.headers['Accept'] = 'application/json';
    if (token != null && token.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $token';
    }

    if (fields != null) {
      request.fields.addAll(fields);
    }

    if (files != null) {
      for (final file in files) {
        request.files.add(http.MultipartFile.fromBytes(
          fileFieldName,
          file.bytes,
          filename: file.name.isNotEmpty ? file.name : 'upload.jpg',
        ));
      }
    }

    if (extraFiles != null) {
      for (final entry in extraFiles.entries) {
        request.files.add(http.MultipartFile.fromBytes(
          entry.key,
          entry.value.bytes,
          filename: entry.value.name.isNotEmpty ? entry.value.name : 'upload.jpg',
        ));
      }
    }

    final streamed = await _client.send(request);
    final response = await http.Response.fromStream(streamed);
    final decoded = _decode(response);
    _getCache.clear();
    return decoded;
  }

  static Map<String, dynamic> _decode(http.Response response) {
    Map<String, dynamic> decoded = {};
    try {
      final raw = jsonDecode(response.body);
      if (raw is Map<String, dynamic>) {
        decoded = raw;
      }
    } catch (_) {}

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }

    String message = decoded['message']?.toString() ?? 'Request failed (${response.statusCode})';
    if (decoded['errors'] is Map) {
      final errors = decoded['errors'] as Map;
      if (errors.isNotEmpty) {
        final first = errors.values.first;
        if (first is List && first.isNotEmpty) {
          message = first.first.toString();
        }
      }
    }
    throw ApiException(message, response.statusCode);
  }
}
