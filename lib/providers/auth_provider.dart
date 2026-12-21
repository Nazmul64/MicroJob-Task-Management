import 'package:flutter/foundation.dart';
import '../core/api_client.dart';

class AuthProvider extends ChangeNotifier {
  Map<String, dynamic>? _user;
  Map<String, dynamic> _settings = {};
  bool _loading = true;

  Map<String, dynamic>? get user => _user;
  Map<String, dynamic> get settings => _settings;
  String get appName => (_settings['app_name'] as String?)?.isNotEmpty == true ? _settings['app_name'] as String : 'Nexplayuk';
  String? get appLogoUrl => _settings['app_logo_url'] as String?;
  double get usdtToBdtRate {
    final r = (_settings['usdt_to_bdt_rate'] as num?)?.toDouble() ?? 120.0;
    return r > 0 ? r : 120.0;
  }

  String get userCurrency {
    final code = _user?['currency']?.toString().toUpperCase().trim() ?? 'BDT';
    return code.isNotEmpty ? code : 'BDT';
  }

  String get userCurrencySymbol => _user?['currency_symbol']?.toString() ?? (userCurrency == 'BDT' ? '৳' : '\$');
  double get userCurrencyRate {
    final r = (_user?['currency_rate'] as num?)?.toDouble();
    if (r != null && r > 0) return r;
    if (userCurrency == 'USDT' || userCurrency == 'USD') return usdtToBdtRate;
    return 1.0;
  }

  bool get isKycVerified => _user?['kyc_verified'] == true;
  String get kycStatus => _user?['kyc_status']?.toString() ?? 'unverified';

  String formatMoney(num bdtAmount, {String? currencyOverride}) {
    final curr = (currencyOverride ?? userCurrency).toUpperCase();
    if (curr == 'BDT') {
      return '৳${bdtAmount.toDouble().toStringAsFixed(2)}';
    }
    if (curr == 'USDT') {
      final val = bdtAmount.toDouble() / usdtToBdtRate;
      return '\$${val.toStringAsFixed(2)} USDT';
    }
    if (currencyOverride == null) {
      final val = bdtAmount.toDouble() / userCurrencyRate;
      return '$userCurrencySymbol${val.toStringAsFixed(2)} $curr';
    }
    return '\$${(bdtAmount.toDouble() / usdtToBdtRate).toStringAsFixed(2)} $curr';
  }

  bool get isLoading => _loading;
  bool get isAuthenticated => _user != null;

  Future<void> loadSettings() async {
    try {
      final res = await ApiClient.get('/settings', withAuth: false);
      if (res['settings'] is Map<String, dynamic>) {
        _settings = res['settings'] as Map<String, dynamic>;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> init() async {
    _loading = true;
    notifyListeners();
    try {
      final token = await ApiClient.getToken();
      if (token != null && token.isNotEmpty) {
        final results = await Future.wait([
          loadSettings(),
          ApiClient.get('/auth/me').catchError((_) => <String, dynamic>{}),
        ]);
        final meRes = results[1] as Map<String, dynamic>;
        if (meRes['user'] is Map<String, dynamic>) {
          _user = meRes['user'] as Map<String, dynamic>;
        } else {
          await ApiClient.clearToken();
          _user = null;
        }
      } else {
        // Load settings in background without blocking first screen
        loadSettings();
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
    required String currency,
    required String password,
    required String passwordConfirmation,
    String? referralCode,
  }) async {
    final payload = <String, dynamic>{
      'name': name.trim(),
      'email': email.trim(),
      'phone': phone.trim(),
      'country': country.trim().isNotEmpty ? country.trim() : 'Bangladesh',
      'currency': currency.trim().isNotEmpty ? currency.trim().toUpperCase() : 'BDT',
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
