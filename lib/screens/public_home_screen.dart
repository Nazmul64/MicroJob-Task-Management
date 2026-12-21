import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/api_client.dart';
import '../providers/auth_provider.dart';
import '../widgets/gold_button.dart';
import '../widgets/remote_image.dart';
import 'login_screen.dart';
import 'register_screen.dart';

class PublicHomeScreen extends StatefulWidget {
  const PublicHomeScreen({super.key});

  @override
  State<PublicHomeScreen> createState() => _PublicHomeScreenState();
}

class _PublicHomeScreenState extends State<PublicHomeScreen> {
  List<dynamic> _sliders = [];
  List<dynamic> _notices = [];
  List<dynamic> _plans = [];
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
        ApiClient.get('/sliders', withAuth: false).catchError((_) => <String, dynamic>{'sliders': []}),
        ApiClient.get('/notices', withAuth: false).catchError((_) => <String, dynamic>{'notices': []}),
        ApiClient.get('/subscriptions/plans', withAuth: false),
      ]);
      if (!mounted) return;
      setState(() {
        _sliders = (results[0]['sliders'] as List?) ?? [];
        _notices = (results[1]['notices'] as List?) ?? [];
        _plans = (results[2]['plans'] as List?) ?? [];
        _sliderPage = 0;
      });
      _startAutoSlide();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openLogin() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
  }

  void _openRegister() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final logoUrl = auth.appLogoUrl;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF0F172A),
        elevation: 1,
        titleSpacing: 14,
        title: (logoUrl != null && logoUrl.isNotEmpty)
            ? RemoteImage(
                logoUrl,
                height: 36,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => Text(
                  auth.appName,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                  overflow: TextOverflow.ellipsis,
                ),
              )
            : Text(
                auth.appName,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                overflow: TextOverflow.ellipsis,
              ),
        actions: [
          TextButton(
            onPressed: _openLogin,
            child: const Text(
              'Login',
              style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12, left: 2),
            child: SizedBox(
              width: 100,
              child: GoldButton(
                onPressed: _openRegister,
                label: 'Register',
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
              ),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.cloud_off, size: 48, color: Colors.grey),
                        const SizedBox(height: 10),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.red),
                        ),
                        const SizedBox(height: 14),
                        GoldButton(onPressed: _load, label: 'Retry'),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(14),
                    children: [
                      // Dynamic Image-Only Slider from Live Server
                      if (_sliders.isNotEmpty) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: SizedBox(
                            height: 175,
                            child: Stack(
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
                                          ? _openRegister
                                          : () async {
                                              final uri = Uri.tryParse(linkUrl);
                                              if (uri != null) {
                                                await launchUrl(uri, mode: LaunchMode.externalApplication);
                                              }
                                            },
                                      child: Container(
                                        color: const Color(0xFF0F172A),
                                        alignment: Alignment.center,
                                        child: RemoteImage(
                                          url,
                                          fit: BoxFit.contain,
                                          width: double.infinity,
                                          errorBuilder: (_, _, _) => Container(color: const Color(0xFF0F172A)),
                                        ),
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
                                          height: 7,
                                          width: active ? 22 : 7,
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
                        const SizedBox(height: 16),
                      ],

                      // Dynamic Notice Board from Live Server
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
                        const SizedBox(height: 6),
                      ],

                      // Available Subscription Packages (Single-line Header matching Website)
                      const Text(
                        'Available Subscription Packages',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'All packages are dynamically synced with the platform.',
                        style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                      ),
                      const SizedBox(height: 12),

                      if (_plans.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(32),
                          child: Center(child: Text('No active packages available right now.')),
                        )
                      else
                        ..._plans.map((raw) {
                          final p = raw as Map<String, dynamic>;
                          final imageUrl = p['image_url'] as String?;
                          final price = ((p['price_bdt'] as num?) ?? 0).toDouble();
                          final profitPct = ((p['profit_percentage'] as num?) ?? 0).toDouble();
                          final profitAmt = ((p['profit_amount'] as num?) ?? 0).toDouble();
                          final totalReturn = ((p['total_return_amount'] as num?) ?? price).toDouble();
                          final minWithdraw = ((p['min_withdrawal_bdt'] as num?) ?? 0).toDouble();
                          final features = (p['features'] as List?) ?? [];

                          return Card(
                            margin: const EdgeInsets.only(bottom: 16),
                            clipBehavior: Clip.antiAlias,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                              side: const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Full Uncropped Package Banner Image
                                if (imageUrl != null && imageUrl.isNotEmpty)
                                  Container(
                                    width: double.infinity,
                                    color: const Color(0xFFF8FAFC),
                                    child: RemoteImage(
                                      imageUrl,
                                      width: double.infinity,
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                                    ),
                                  ),
                                Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              p['name']?.toString() ?? '',
                                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFECFDF5),
                                              borderRadius: BorderRadius.circular(99),
                                              border: Border.all(color: const Color(0xFFA7F3D0)),
                                            ),
                                            child: Text(
                                              p['duration_label']?.toString() ?? '',
                                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF047857)),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.baseline,
                                        textBaseline: TextBaseline.alphabetic,
                                        children: [
                                          Text(
                                            '৳${price.toStringAsFixed(2)}',
                                            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Color(0xFF0F172A)),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            '/ ${p['duration_label']}',
                                            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                                          ),
                                        ],
                                      ),
                                      if (profitPct > 0) ...[
                                        const SizedBox(height: 10),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFECFDF5),
                                            borderRadius: BorderRadius.circular(12),
                                            border: Border.all(color: const Color(0xFFA7F3D0)),
                                          ),
                                          child: Column(
                                            children: [
                                              Row(
                                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                children: [
                                                  Text(
                                                    'Extra Profit (${profitPct.toStringAsFixed(0)}%)',
                                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF065F46)),
                                                  ),
                                                  Text(
                                                    '+৳${profitAmt.toStringAsFixed(2)}',
                                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF047857)),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 4),
                                              Row(
                                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                children: [
                                                  const Text(
                                                    'Total Return',
                                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF065F46)),
                                                  ),
                                                  Text(
                                                    '৳${totalReturn.toStringAsFixed(2)}',
                                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Color(0xFF064E3B)),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                      if ((p['description'] as String?)?.isNotEmpty == true) ...[
                                        const SizedBox(height: 10),
                                        Text(
                                          p['description'].toString(),
                                          style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
                                        ),
                                      ],
                                      const SizedBox(height: 12),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          const Text('Daily Task Limit', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                                          Text('${p['daily_task_limit']} tasks/day', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                                        ],
                                      ),
                                      if (minWithdraw > 0) ...[
                                        const SizedBox(height: 4),
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            const Text('Min Withdrawal', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                                            Text('৳${minWithdraw.toStringAsFixed(2)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                                          ],
                                        ),
                                      ],
                                      if (features.isNotEmpty) ...[
                                        const SizedBox(height: 8),
                                        ...features.map((f) => Padding(
                                              padding: const EdgeInsets.only(bottom: 3),
                                              child: Text(
                                                '${(f as Map)['label']}',
                                                style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                                              ),
                                            )),
                                      ],
                                      const SizedBox(height: 14),
                                      GoldButton(
                                        onPressed: _openRegister,
                                        label: 'Register to Purchase →',
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                ),
    );
  }
}
