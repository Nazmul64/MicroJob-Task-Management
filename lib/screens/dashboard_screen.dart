import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../core/api_client.dart';
import '../providers/auth_provider.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ApiClient.get('/dashboard');
      setState(() => _data = res);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _changeProfilePicture() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    try {
      await ApiClient.postMultipart(
        '/auth/profile',
        files: [File(picked.path)],
        fileFieldName: 'avatar',
      );
      if (mounted) {
        await context.read<AuthProvider>().init();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: const Text('Profile picture updated!'), backgroundColor: Colors.green.shade700),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red.shade700),
        );
      }
    }
  }

  String _formatDate(String? iso) {
    if (iso == null) return 'N/A';
    try {
      return DateFormat('dd MMM yyyy').format(DateTime.parse(iso).toLocal());
    } catch (_) {
      return iso;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('Retry')),
          ],
        ),
      );
    }

    final d = _data!;
    final hasSub = d['active_subscription'] == true;
    final isFreeTrial = d['is_free_trial_mode'] == true;
    final freeSlots = (d['free_trial_slots'] as Map<String, dynamic>?) ?? {};
    final slots = (d['today_task_slots'] as Map<String, dynamic>?) ?? {};

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // User Greeting + Subscription / Free Trial Banner
          Card(
            color: hasSub ? Colors.indigo.shade700 : Colors.blue.shade700,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      GestureDetector(
                        onTap: _changeProfilePicture,
                        child: Builder(builder: (context) {
                          final avatarUrl = context.watch<AuthProvider>().user?['avatar_url'] as String?;
                          return Stack(
                            children: [
                              CircleAvatar(
                                radius: 24,
                                backgroundColor: Colors.white24,
                                backgroundImage: (avatarUrl != null && avatarUrl.isNotEmpty) ? NetworkImage(avatarUrl) : null,
                                child: (avatarUrl == null || avatarUrl.isEmpty)
                                    ? Text(
                                        (d['user_name']?.toString().isNotEmpty == true ? d['user_name'].toString()[0].toUpperCase() : 'U'),
                                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                                      )
                                    : null,
                              ),
                              const Positioned(
                                right: 0,
                                bottom: 0,
                                child: CircleAvatar(
                                  radius: 8,
                                  backgroundColor: Colors.white,
                                  child: Icon(Icons.camera_alt, size: 10, color: Colors.indigo),
                                ),
                              ),
                            ],
                          );
                        }),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Hello, ${d['user_name'] ?? 'User'}',
                              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                            ),
                            const Text('Tap photo to change profile picture', style: TextStyle(color: Colors.white70, fontSize: 11)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Chip(
                        label: Text(hasSub
                            ? '${d['package_name']} (Active)'
                            : (isFreeTrial
                                ? 'Free Trial (${freeSlots['remaining'] ?? 0}/${freeSlots['limit'] ?? 3} Left)'
                                : 'No Active Subscription')),
                        backgroundColor: hasSub ? const Color(0xFFD1FAE5) : Colors.white,
                      ),
                      const SizedBox(width: 8),
                      if (hasSub)
                        Text(
                          '${d['remaining_validity_days']} days left',
                          style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600),
                        ),
                    ],
                  ),
                  if (hasSub) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Expires: ${_formatDate(d['subscription_expiration_date'] as String?)}',
                      style: const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ] else ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Free trial earnings are added to your wallet. Buy any package to unlock withdrawals!',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Today's Task Slots
          Card(
            child: ListTile(
              leading: const CircleAvatar(backgroundColor: Colors.indigo, child: Icon(Icons.bolt, color: Colors.white)),
              title: const Text("Today's Task Slots", style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('Used ${slots['used_today'] ?? 0} of ${slots['daily_limit'] ?? 0} daily slots'),
              trailing: Text(
                '${slots['remaining_today'] ?? 0} left',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.indigo),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // KPI Grid
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: [
              _kpiCard('Available Wallet', '৳${(d['available_wallet_balance'] ?? 0).toStringAsFixed(2)}', Colors.green),
              _kpiCard("Today's Approved", '৳${(d['today_approved_earnings'] ?? 0).toStringAsFixed(2)}', Colors.teal),
              _kpiCard('Pending Earnings', '৳${(d['pending_earnings'] ?? 0).toStringAsFixed(2)}', Colors.orange),
              _kpiCard('Completed Tasks', '${d['completed_tasks'] ?? 0}', Colors.indigo),
              _kpiCard('Pending Reviews', '${d['pending_reviews'] ?? 0}', Colors.amber.shade800),
              _kpiCard('Approved Tasks', '${d['approved_tasks'] ?? 0}', Colors.green.shade700),
            ],
          ),
        ],
      ),
    );
  }

  Widget _kpiCard(String label, String value, Color accent) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 6),
            Text(value, style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: accent)),
          ],
        ),
      ),
    );
  }
}
