import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/api_client.dart';
import '../providers/auth_provider.dart';
import '../widgets/gold_button.dart';
import '../widgets/remote_image.dart';
import 'kyc_screen.dart';
import 'profile_screen.dart';
import 'support_screen.dart';

class DashboardScreen extends StatefulWidget {
  final VoidCallback? onOpenDeposit;
  final VoidCallback? onOpenWithdraw;
  final VoidCallback? onOpenTasks;
  final VoidCallback? onOpenPlans;
  const DashboardScreen({
    super.key,
    this.onOpenDeposit,
    this.onOpenWithdraw,
    this.onOpenTasks,
    this.onOpenPlans,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Map<String, dynamic>? _data;
  List<dynamic> _sliders = [];
  List<dynamic> _notices = [];
  final PageController _sliderCtrl = PageController();
  Timer? _sliderTimer;
  int _sliderPage = 0;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _sliderTimer?.cancel();
    _sliderCtrl.dispose();
    super.dispose();
  }

  void _startAutoSlide() {
    _sliderTimer?.cancel();
    if (_sliders.length <= 1) return;
    _sliderTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_sliderCtrl.hasClients) return;
      _sliderPage = (_sliderPage + 1) % _sliders.length;
      _sliderCtrl.animateToPage(
        _sliderPage,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      );
      if (mounted) setState(() {});
    });
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        ApiClient.get('/dashboard'),
        ApiClient.get('/sliders', withAuth: false).catchError((_) => <String, dynamic>{'sliders': []}),
        ApiClient.get('/notices', withAuth: false).catchError((_) => <String, dynamic>{'notices': []}),
      ]);
      setState(() {
        _data = results[0];
        _sliders = (results[1]['sliders'] as List?) ?? [];
        _notices = (results[2]['notices'] as List?) ?? [];
        _sliderPage = 0;
      });
      _startAutoSlide();
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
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
          // Clean Image-Only Slider (Zero Empty Padding)
          if (_sliders.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: AspectRatio(
                aspectRatio: 2.75,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PageView.builder(
                      controller: _sliderCtrl,
                      itemCount: _sliders.length,
                      onPageChanged: (i) => setState(() => _sliderPage = i),
                      itemBuilder: (_, i) {
                        final sl = _sliders[i] as Map<String, dynamic>;
                        final url = sl['image_url']?.toString() ?? '';
                        final linkUrl = sl['link_url']?.toString().trim() ?? '';
                        return GestureDetector(
                          onTap: linkUrl.isEmpty
                              ? null
                              : () async {
                                  final uri = Uri.tryParse(linkUrl);
                                  if (uri != null) {
                                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                                  }
                                },
                          child: RemoteImage(
                            url,
                            fit: BoxFit.cover,
                            width: double.infinity,
                            height: double.infinity,
                            errorBuilder: (_, _, _) => Container(color: const Color(0xFF0F172A)),
                          ),
                        );
                      },
                    ),
                    if (_sliders.length > 1)
                      Positioned(
                        bottom: 8,
                        left: 0,
                        right: 0,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(_sliders.length, (idx) {
                            final active = idx == _sliderPage;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 250),
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              height: 6,
                              width: active ? 20 : 6,
                              decoration: BoxDecoration(
                                color: active ? GoldButton.dotGold : Colors.white70,
                                borderRadius: BorderRadius.circular(99),
                              ),
                            );
                          }),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],

          // Dynamic Notice Board (Synced from Admin Panel)
          if (_notices.isNotEmpty) ...[
            ..._notices.map((raw) {
              final n = raw as Map<String, dynamic>;
              final type = n['type']?.toString() ?? 'info';
              final bg = type == 'urgent'
                  ? Colors.red.shade50
                  : (type == 'warning'
                      ? Colors.amber.shade50
                      : (type == 'success' ? Colors.green.shade50 : Colors.lightBlue.shade50));
              final border = type == 'urgent'
                  ? Colors.red.shade200
                  : (type == 'warning'
                      ? Colors.amber.shade300
                      : (type == 'success' ? Colors.green.shade200 : Colors.lightBlue.shade200));
              final accent = type == 'urgent'
                  ? Colors.red.shade700
                  : (type == 'warning'
                      ? Colors.amber.shade900
                      : (type == 'success' ? Colors.green.shade800 : Colors.blue.shade800));
              final icon = type == 'urgent'
                  ? Icons.campaign_rounded
                  : (type == 'warning'
                      ? Icons.warning_amber_rounded
                      : (type == 'success' ? Icons.check_circle_outline : Icons.notifications_active_outlined));

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: border),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, color: accent, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            n['title']?.toString() ?? 'Notice',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: accent),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            n['body']?.toString() ?? '',
                            style: const TextStyle(fontSize: 12, color: Colors.black87, height: 1.35),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 4),
          ],

          // User Greeting + Subscription / Free Trial Banner
          Card(
            color: hasSub ? const Color(0xFF0F172A) : const Color(0xFF065F46),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () async {
                          await Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen()));
                          _load();
                        },
                        child: Builder(builder: (context) {
                          final avatarUrl = context.watch<AuthProvider>().user?['avatar_url'] as String?;
                          return Stack(
                            children: [
                              if (avatarUrl != null && avatarUrl.isNotEmpty)
                                ClipOval(
                                  child: RemoteImage(
                                    avatarUrl,
                                    width: 48,
                                    height: 48,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => CircleAvatar(
                                      radius: 24,
                                      backgroundColor: Colors.white24,
                                      child: Text(
                                        (d['user_name']?.toString().isNotEmpty == true ? d['user_name'].toString()[0].toUpperCase() : 'U'),
                                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                                      ),
                                    ),
                                  ),
                                )
                              else
                                CircleAvatar(
                                  radius: 24,
                                  backgroundColor: Colors.white24,
                                  child: Text(
                                    (d['user_name']?.toString().isNotEmpty == true ? d['user_name'].toString()[0].toUpperCase() : 'U'),
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                                  ),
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
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    'Hello, ${d['user_name'] ?? 'User'}',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                if (d['kyc_verified'] == true) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.lightBlueAccent.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(99),
                                      border: Border.all(color: Colors.lightBlueAccent.withValues(alpha: 0.7)),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.verified, color: Colors.lightBlueAccent, size: 15),
                                        SizedBox(width: 3),
                                        Text('Verified', style: TextStyle(color: Colors.lightBlueAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            Text(
                              'Currency: ${d['currency'] ?? 'BDT'} • Tap photo to change picture',
                              style: const TextStyle(color: Colors.white70, fontSize: 11),
                            ),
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

          // Prominent Deposit, Withdraw, Support & Browse All Quick Actions
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                  padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
                ),
                onPressed: widget.onOpenDeposit,
                icon: const Icon(Icons.add_circle_outline, size: 17),
                label: const Text('Deposit', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0F172A),
                  padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
                ),
                onPressed: widget.onOpenWithdraw,
                icon: const Icon(Icons.payments_outlined, size: 17),
                label: const Text('Withdraw', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0284C7),
                  backgroundColor: const Color(0xFFF0F9FF),
                  side: const BorderSide(color: Color(0xFFBAE6FD)),
                  padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
                ),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SupportScreen())),
                icon: const Icon(Icons.support_agent, size: 17),
                label: const Text('Support', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF4F46E5),
                  padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
                ),
                onPressed: widget.onOpenTasks,
                icon: const Icon(Icons.search_rounded, size: 17),
                label: const Text('Browse All Jobs', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              ),
            ],
          ),
          const SizedBox(height: 12),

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

          // KYC Blue Tick Status Banner
          if (d['kyc_verified'] != true)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                color: Colors.lightBlue.shade50,
                child: ListTile(
                  leading: Icon(
                    d['kyc_status'] == 'pending' ? Icons.hourglass_top : Icons.verified_user_outlined,
                    color: Colors.blue.shade700,
                  ),
                  title: Text(
                    d['kyc_status'] == 'pending' ? 'KYC Pending Admin Review' : 'Verify KYC for Blue Tick Badge',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  subtitle: const Text('NID (Front/Back), Driving License, Passport or Student Birth Certificate', style: TextStyle(fontSize: 11)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => const KycScreen()));
                    _load();
                  },
                ),
              ),
            ),

          // KPI Grid
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: [
              _kpiCard(
                'Available Wallet (${d['currency'] ?? 'BDT'})',
                d['available_wallet_balance_formatted']?.toString() ?? '৳${(d['available_wallet_balance'] ?? 0).toStringAsFixed(2)}',
                Colors.green,
              ),
              _kpiCard(
                "Today's Approved",
                d['today_approved_earnings_formatted']?.toString() ?? '৳${(d['today_approved_earnings'] ?? 0).toStringAsFixed(2)}',
                Colors.teal,
              ),
              _kpiCard(
                'Pending Earnings',
                d['pending_earnings_formatted']?.toString() ?? '৳${(d['pending_earnings'] ?? 0).toStringAsFixed(2)}',
                Colors.orange,
              ),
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
