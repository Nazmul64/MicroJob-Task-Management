import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/api_client.dart';
import '../core/app_toast.dart';
import '../providers/auth_provider.dart';
import '../widgets/gold_button.dart';
import '../widgets/remote_image.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _refCtrl = TextEditingController();

  List<String> _countries = ['Bangladesh'];
  List<Map<String, dynamic>> _currencies = [
    {'code': 'BDT', 'label': 'BDT — Bangladeshi Taka (৳)'},
    {'code': 'USD', 'label': 'USD — US Dollar (\$)'},
    {'code': 'USDT', 'label': 'USDT — Tether (USDT)'},
  ];
  Map<String, dynamic> _countryCurrencyMap = {'Bangladesh': 'BDT'};

  String _selectedCountry = 'Bangladesh';
  String _selectedCurrency = 'BDT';
  bool _loadingCountries = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadCountriesAndCurrencies();
  }

  Future<void> _loadCountriesAndCurrencies() async {
    try {
      final res = await ApiClient.get('/countries', withAuth: false);
      final list = ((res['countries'] as List?) ?? []).map((e) => e.toString()).toList();
      final currList = ((res['currencies'] as List?) ?? [])
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();
      final ccMap = (res['country_currencies'] as Map<String, dynamic>?) ?? {};

      if (mounted) {
        setState(() {
          if (list.isNotEmpty) _countries = list;
          if (currList.isNotEmpty) _currencies = currList;
          if (ccMap.isNotEmpty) _countryCurrencyMap = ccMap;
          _selectedCountry = (res['default_country'] as String?) ?? 'Bangladesh';
          _selectedCurrency = (_countryCurrencyMap[_selectedCountry]?.toString()) ?? 'BDT';
        });
      }
    } catch (_) {
      // Keeps defaults if offline
    } finally {
      if (mounted) setState(() => _loadingCountries = false);
    }
  }

  String _currencyLabel(String code) {
    final found = _currencies.firstWhere(
      (c) => c['code']?.toString() == code,
      orElse: () => {'label': code},
    );
    return found['label']?.toString() ?? code;
  }

  Future<void> _pickCountryModal() async {
    String query = '';
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final q = query.toLowerCase().trim();
          final filtered = _countries
              .where((c) => q.isEmpty || c.toLowerCase().contains(q))
              .toList();

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.78,
            builder: (_, scrollCtrl) => Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text('Select Country (${_countries.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Search country...',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (v) => setModalState(() => query = v),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      controller: scrollCtrl,
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final country = filtered[i];
                        final selected = country == _selectedCountry;
                        return ListTile(
                          dense: true,
                          title: Text(
                            country,
                            style: TextStyle(
                              fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                              color: selected ? const Color(0xFF059669) : null,
                            ),
                          ),
                          trailing: selected ? const Icon(Icons.check_circle, color: Color(0xFF059669), size: 18) : null,
                          onTap: () {
                            Navigator.pop(ctx);
                            setState(() {
                              _selectedCountry = country;
                              final mapped = _countryCurrencyMap[country]?.toString();
                              if (mapped != null && mapped.isNotEmpty) {
                                _selectedCurrency = mapped;
                              }
                            });
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _pickCurrencyModal() async {
    String query = '';
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final q = query.toLowerCase().trim();
          final filtered = _currencies.where((c) {
            final label = (c['label']?.toString() ?? '').toLowerCase();
            return q.isEmpty || label.contains(q);
          }).toList();

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.78,
            builder: (_, scrollCtrl) => Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text('Select Currency (${_currencies.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Search currency (e.g. BDT, USD, USDT, INR, EUR)...',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (v) => setModalState(() => query = v),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      controller: scrollCtrl,
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final item = filtered[i];
                        final code = item['code']?.toString() ?? '';
                        final label = item['label']?.toString() ?? code;
                        final selected = code == _selectedCurrency;
                        return ListTile(
                          dense: true,
                          title: Text(
                            label,
                            style: TextStyle(
                              fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                              color: selected ? const Color(0xFF059669) : null,
                            ),
                          ),
                          trailing: selected ? const Icon(Icons.check_circle, color: Color(0xFF059669), size: 18) : null,
                          onTap: () {
                            Navigator.pop(ctx);
                            setState(() => _selectedCurrency = code);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      await context.read<AuthProvider>().register(
            name: _nameCtrl.text,
            email: _emailCtrl.text,
            phone: _phoneCtrl.text,
            country: _selectedCountry,
            currency: _selectedCurrency,
            password: _passCtrl.text,
            passwordConfirmation: _confirmCtrl.text,
            referralCode: _refCtrl.text,
          );
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (e) {
      if (mounted) {
        AppToast.show(context, type: AppToastType.error, title: 'Registration Error', message: e.toString());
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Widget _fieldLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
      );

  InputDecoration _inputDeco(String hint) => InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
      );

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final logoUrl = auth.appLogoUrl;

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF0F172A),
        elevation: 0.5,
        title: const Text('Create Account', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Container(
              padding: const EdgeInsets.all(26),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: (logoUrl != null && logoUrl.isNotEmpty)
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: RemoteImage(
                              logoUrl,
                              height: 52,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(color: const Color(0xFF0F172A), borderRadius: BorderRadius.circular(12)),
                                child: const Icon(Icons.task_alt_rounded, size: 30, color: Color(0xFFEFC963)),
                              ),
                            ),
                          )
                        : Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(color: const Color(0xFF0F172A), borderRadius: BorderRadius.circular(12)),
                            child: const Icon(Icons.task_alt_rounded, size: 30, color: Color(0xFFEFC963)),
                          ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Join ${auth.appName}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Register once to work on both Web & Mobile App',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                  ),
                  const SizedBox(height: 20),
                  _fieldLabel('Full Name'),
                  TextField(controller: _nameCtrl, decoration: _inputDeco('Enter your name')),
                  const SizedBox(height: 12),
                  _fieldLabel('Email Address'),
                  TextField(controller: _emailCtrl, keyboardType: TextInputType.emailAddress, decoration: _inputDeco('Enter your email')),
                  const SizedBox(height: 12),
                  _fieldLabel('Phone Number'),
                  TextField(controller: _phoneCtrl, keyboardType: TextInputType.phone, decoration: _inputDeco('Enter your phone number')),
                  const SizedBox(height: 12),
                  _fieldLabel('Country (${_loadingCountries ? 'Loading...' : '${_countries.length} Countries'})'),
                  InkWell(
                    onTap: _pickCountryModal,
                    borderRadius: BorderRadius.circular(12),
                    child: InputDecorator(
                      decoration: _inputDeco('').copyWith(suffixIcon: const Icon(Icons.keyboard_arrow_down)),
                      child: Text(_selectedCountry, style: const TextStyle(fontSize: 14)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _fieldLabel('Account Currency *'),
                  InkWell(
                    onTap: _pickCurrencyModal,
                    borderRadius: BorderRadius.circular(12),
                    child: InputDecorator(
                      decoration: _inputDeco('').copyWith(suffixIcon: const Icon(Icons.keyboard_arrow_down)),
                      child: Text(_currencyLabel(_selectedCurrency), style: const TextStyle(fontSize: 14), overflow: TextOverflow.ellipsis),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text('All dashboard balances will display in your selected currency.', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                  ),
                  const SizedBox(height: 12),
                  _fieldLabel('Password'),
                  TextField(controller: _passCtrl, obscureText: true, decoration: _inputDeco('Enter your password')),
                  const SizedBox(height: 12),
                  _fieldLabel('Confirm Password'),
                  TextField(controller: _confirmCtrl, obscureText: true, decoration: _inputDeco('Confirm your password')),
                  const SizedBox(height: 12),
                  _fieldLabel('Referral Code (Optional)'),
                  TextField(controller: _refCtrl, textCapitalization: TextCapitalization.characters, decoration: _inputDeco('Enter referral code')),
                  const SizedBox(height: 22),
                  GoldButton(
                    onPressed: _submitting ? null : _submit,
                    loading: _submitting,
                    label: 'Create Account & Choose Package →',
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('Already have an account? ', style: TextStyle(fontSize: 13, color: Color(0xFF64748B))),
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: const Text(
                          'Sign In',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF047857)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
