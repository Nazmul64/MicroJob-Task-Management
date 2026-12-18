import 'package:flutter/foundation.dart';
import '../core/api_client.dart';

class AuthProvider extends ChangeNotifier {
  Map<String, dynamic>? _user;
  Map<String, dynamic> _settings = {};
  bool _loading = true;

  Map<String, dynamic>? get user => _user;
  Map<String, dynamic> get settings => _settings;
  String get appName => (_settings['app_name'] as String?)?.isNotEmpty == true ? _settings['app_name'] as String : 'Task Platform';
  String? get appLogoUrl => _settings['app_logo_url'] as String?;
  bool get isLoading => _loading;
  bool get isAuthenticated => _user != null;

  Future<void> loadSettings() async {
    try {
      final res = await ApiClient.get('/settings');
      if (res['settings'] is Map<String, dynamic>) {
        _settings = res['settings'] as Map<String, dynamic>;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> init() async {
    _loading = true;
    notifyListeners();
    await loadSettings();
    try {
      final token = await ApiClient.getToken();
      if (token != null && token.isNotEmpty) {
        final res = await ApiClient.get('/auth/me');
        _user = res['user'] as Map<String, dynamic>?;
      }
    } catch (_) {
      await ApiClient.clearToken();
      _user = null;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> login(String emailOrPhone, String password) async {
    final res = await ApiClient.post(
      '/auth/login',
      {'email': emailOrPhone.trim(), 'password': password},
      withAuth: false,
    );
    await ApiClient.saveToken(res['token'] as String);
    _user = res['user'] as Map<String, dynamic>;
    notifyListeners();
  }

  Future<void> register({
    required String name,
    required String email,
    required String phone,
    required String country,
    required String password,
    required String passwordConfirmation,
    String? referralCode,
  }) async {
    final payload = <String, dynamic>{
      'name': name.trim(),
      'email': email.trim(),
      'phone': phone.trim(),
      'country': country.trim().isNotEmpty ? country.trim() : 'Bangladesh',
      'password': password,
      'password_confirmation': passwordConfirmation,
    };
    if (referralCode != null && referralCode.trim().isNotEmpty) {
      payload['referral_code'] = referralCode.trim().toUpperCase();
    }
    final res = await ApiClient.post(
      '/auth/register',
      payload,
      withAuth: false,
    );
    await ApiClient.saveToken(res['token'] as String);
    _user = res['user'] as Map<String, dynamic>;
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await ApiClient.post('/auth/logout', {});
    } catch (_) {}
    await ApiClient.clearToken();
    _user = null;
    notifyListeners();
  }
}
