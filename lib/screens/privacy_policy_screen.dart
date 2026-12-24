import 'package:flutter/material.dart';
import '../core/api_client.dart';

class PrivacyPolicyScreen extends StatefulWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  State<PrivacyPolicyScreen> createState() => _PrivacyPolicyScreenState();
}

class _PrivacyPolicyScreenState extends State<PrivacyPolicyScreen> {
  String _title = 'Privacy Policy';
  String _policy = '';
  String _terms = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ApiClient.get('/privacy-policy', withAuth: false);
      if (mounted) {
        setState(() {
          _title = res['app_name']?.toString() ?? 'Privacy Policy';
          _policy = res['privacy_policy']?.toString() ?? '';
          _terms = res['terms_of_service']?.toString() ?? '';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _policy = 'Unable to load Privacy Policy right now. Please try again later.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy Policy & Safety')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('$_title — Social Community & Workspace', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      const Divider(height: 24),
                      SelectableText(_policy, style: const TextStyle(fontSize: 13.5, height: 1.55, color: Color(0xFF334155))),
                      if (_terms.trim().isNotEmpty) ...[
                        const Divider(height: 30),
                        const Text('Terms of Service', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        SelectableText(_terms, style: const TextStyle(fontSize: 13.5, height: 1.55, color: Color(0xFF334155))),
                      ],
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
