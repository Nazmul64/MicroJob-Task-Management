import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/api_client.dart';
import '../core/app_toast.dart';
import '../providers/auth_provider.dart';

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
  String _selectedCountry = 'Bangladesh';
  bool _loadingCountries = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadCountries();
  }

  Future<void> _loadCountries() async {
    try {
      final res = await ApiClient.get('/countries', withAuth: false);
      final list = ((res['countries'] as List?) ?? []).map((e) => e.toString()).toList();
      if (mounted && list.isNotEmpty) {
        setState(() {
          _countries = list;
          _selectedCountry = (res['default_country'] as String?) ?? 'Bangladesh';
        });
      }
    } catch (_) {
      // Keeps Bangladesh default if offline
    } finally {
      if (mounted) setState(() => _loadingCountries = false);
    }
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
                  Text(
                    'Select Country (${_countries.length})',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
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
                              color: selected ? Colors.indigo : null,
                            ),
                          ),
                          trailing: selected ? const Icon(Icons.check_circle, color: Colors.indigo, size: 18) : null,
                          onTap: () {
                            Navigator.pop(ctx);
                            setState(() => _selectedCountry = country);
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
            password: _passCtrl.text,
            passwordConfirmation: _confirmCtrl.text,
            referralCode: _refCtrl.text,
          );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        AppToast.show(
          context,
          type: AppToastType.error,
          title: 'Registration Error',
          message: e.toString(),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create Account')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Full Name', border: OutlineInputBorder())),
            const SizedBox(height: 14),
            TextField(controller: _emailCtrl, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email Address', border: OutlineInputBorder())),
            const SizedBox(height: 14),
            TextField(controller: _phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone Number', border: OutlineInputBorder())),
            const SizedBox(height: 14),
            InkWell(
              onTap: _pickCountryModal,
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Country (${_loadingCountries ? 'Loading...' : '${_countries.length} Countries'})',
                  border: const OutlineInputBorder(),
                  suffixIcon: const Icon(Icons.arrow_drop_down),
                ),
                child: Text(_selectedCountry, style: const TextStyle(fontSize: 15)),
              ),
            ),
            const SizedBox(height: 14),
            TextField(controller: _passCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Password', border: OutlineInputBorder())),
            const SizedBox(height: 14),
            TextField(controller: _confirmCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Confirm Password', border: OutlineInputBorder())),
            const SizedBox(height: 14),
            TextField(controller: _refCtrl, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'Referral Code (Optional, e.g. REF10001)', border: OutlineInputBorder())),
            const SizedBox(height: 22),
            FilledButton(
              onPressed: _submitting ? null : _submit,
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
              child: _submitting
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Register'),
            ),
          ],
        ),
      ),
    );
  }
}
