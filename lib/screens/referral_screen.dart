import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/api_client.dart';
import '../widgets/remote_image.dart';

class ReferralScreen extends StatefulWidget {
  final bool embedded;
  const ReferralScreen({super.key, this.embedded = false});

  @override
  State<ReferralScreen> createState() => _ReferralScreenState();
}

class _ReferralScreenState extends State<ReferralScreen> {
  Map<String, dynamic>? _dash;
  Map<String, dynamic>? _tree;
  Map<String, dynamic> _network = {};
  List<dynamic> _commissions = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        ApiClient.get('/v1/referral/dashboard'),
        ApiClient.get('/v1/referral/network'),
        ApiClient.get('/v1/referral/commissions'),
      ]);
      setState(() {
        _dash = results[0];
        _network = (results[1]['network'] as Map<String, dynamic>?) ?? {};
        _tree = results[1]['tree'] as Map<String, dynamic>?;
        _commissions = (results[2]['commissions'] as List?) ?? [];
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _copy(String value, String label) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label copied to clipboard!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = _loading
        ? const Center(child: CircularProgressIndicator())
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                  // Referral Code & Link Card
                  Card(
                    color: Colors.indigo.shade700,
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('My Unique Referral Code', style: TextStyle(color: Colors.white70, fontSize: 12)),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
                                child: Text(
                                  _dash?['referral_code']?.toString() ?? 'N/A',
                                  style: TextStyle(color: Colors.indigo.shade900, fontWeight: FontWeight.bold, fontSize: 18, letterSpacing: 1.2),
                                ),
                              ),
                              const SizedBox(width: 10),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
                                onPressed: () => _copy(_dash?['referral_code']?.toString() ?? '', 'Referral Code'),
                                icon: const Icon(Icons.copy, size: 16),
                                label: const Text('Copy'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Share your unique referral code or scan the QR code below.',
                            style: TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.indigo.shade800),
                              onPressed: () {
                                final code = _dash?['referral_code']?.toString() ?? '';
                                _copy(code, 'Referral Code');
                                ApiClient.post('/v1/referral/share', {'channel': 'app_copy'}).catchError((_) => <String, dynamic>{});
                              },
                              icon: const Icon(Icons.copy_rounded),
                              label: const Text('Copy & Share Referral Code'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // QR Code Card (Dynamic from Referral Link)
                  if ((_dash?['web_link']?.toString() ?? '').isNotEmpty) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: RemoteImage(
                                'https://api.qrserver.com/v1/create-qr-code/?size=180x180&data=${Uri.encodeComponent(_dash!['web_link'].toString())}',
                                width: 96,
                                height: 96,
                                fit: BoxFit.contain,
                                errorBuilder: (_, _, _) => const SizedBox(
                                  width: 96,
                                  height: 96,
                                  child: Center(child: Icon(Icons.qr_code_2, size: 64, color: Colors.indigo)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Referral QR Code', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                                  SizedBox(height: 4),
                                  Text(
                                    'Scan this QR code to open your unique referral registration link directly on any phone.',
                                    style: TextStyle(fontSize: 12, color: Colors.grey),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // KPI Grid (Includes Network Package Purchases!)
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 1.75,
                    children: [
                      _statCard('Direct Referrals (L1)', '${_dash?['total_direct_referrals'] ?? 0}', Colors.indigo),
                      _statCard('Total Network', '${_dash?['total_network_referrals'] ?? 0}', Colors.deepPurple),
                      _statCard('Referral Earnings', '৳${((_dash?['available_referral_earnings'] as num?) ?? 0).toStringAsFixed(2)}', Colors.green.shade700),
                      _statCard('Pending Commission', '৳${((_dash?['pending_commission'] as num?) ?? 0).toStringAsFixed(2)}', Colors.orange.shade700),
                      _statCard('Network Pkg Purchases', '${_dash?['total_successful_purchases'] ?? 0}', Colors.teal.shade700),
                      _statCard('Total Earned (All)', '৳${((_dash?['total_referral_earnings'] as num?) ?? 0).toStringAsFixed(2)}', Colors.blue.shade700),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Active Commission Levels
                  const Text('Active Commission Levels', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  ...(((_dash?['active_levels'] as List?) ?? []).map((raw) {
                    final lvl = raw as Map<String, dynamic>;
                    final isPct = lvl['commission_type'] == 'percentage';
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.indigo.shade50,
                          child: Text('L${lvl['level_number']}', style: TextStyle(color: Colors.indigo.shade800, fontWeight: FontWeight.bold)),
                        ),
                        title: Text(lvl['level_name']?.toString() ?? 'Level ${lvl['level_number']}'),
                        trailing: Text(
                          isPct ? '${lvl['commission_value']}%' : '৳${lvl['commission_value']}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.green),
                        ),
                      ),
                    );
                  })),
                  const SizedBox(height: 16),

                  // Visual Referral Tree (With Profile Pictures)
                  if (_tree != null) ...[
                    const Text('My Referral Tree (Visual Network)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Card(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.all(16),
                        child: _buildTreeNode(_tree!),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Multi-Level Network
                  const Text('My Referral Network (Privacy-Safe View)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  ..._network.entries.map((entry) {
                    final members = (entry.value as List?) ?? [];
                    return ExpansionTile(
                      title: Text('Level ${entry.key} (${members.length} members)', style: const TextStyle(fontWeight: FontWeight.w600)),
                      children: members.isEmpty
                          ? [const ListTile(title: Text('No members yet.', style: TextStyle(color: Colors.grey, fontSize: 13)))]
                          : members.map((raw) {
                              final m = raw as Map<String, dynamic>;
                              return ListTile(
                                title: Text(m['display_name']?.toString() ?? 'Member'),
                                subtitle: Text('Purchases: ${m['verified_purchases'] ?? 0}'),
                                trailing: Chip(
                                  label: Text(m['active_package']?.toString() ?? 'Free Trial', style: const TextStyle(fontSize: 11)),
                                ),
                              );
                            }).toList(),
                    );
                  }),
                  const SizedBox(height: 16),

                  // Commission History
                  const Text('Commission History', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  if (_commissions.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(child: Text('No referral commissions yet.', style: TextStyle(color: Colors.grey))),
                    )
                  else
                    ..._commissions.map((raw) {
                      final c = raw as Map<String, dynamic>;
                      final status = c['status']?.toString() ?? 'pending';
                      return Card(
                        child: ListTile(
                          title: Text('${c['referred_member']} • ${c['package_name'] ?? 'Package'}'),
                          subtitle: Text('L${c['level_number']} • ${c['commission_code']} • ${status.toUpperCase()}'),
                          trailing: Text(
                            '+৳${((c['commission_amount'] as num?) ?? 0).toStringAsFixed(2)}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: status == 'approved' ? Colors.green.shade700 : Colors.orange.shade800,
                            ),
                          ),
                        ),
                      );
                    }),
                ],
              ),
            );

    if (widget.embedded) {
      return content;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Referral & Commissions')),
      body: content,
    );
  }

  Widget _buildTreeNode(Map<String, dynamic> node) {
    final level = (node['level'] as int?) ?? 0;
    final avatarUrl = node['avatar_url'] as String?;
    final name = node['display_name']?.toString() ?? 'User';
    final pkg = node['active_package']?.toString() ?? 'Free Trial';
    final comm = ((node['commission_earned'] as num?) ?? 0).toDouble();
    final children = ((node['children'] as List?) ?? []).cast<Map<String, dynamic>>();

    final colors = [Colors.green, Colors.redAccent, Colors.amber.shade700, Colors.blue];
    final borderColor = colors[level % colors.length];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 118,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor, width: 2),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4)],
          ),
          child: Column(
            children: [
              if (avatarUrl != null && avatarUrl.isNotEmpty)
                ClipOval(
                  child: RemoteImage(
                    avatarUrl,
                    width: 44,
                    height: 44,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => CircleAvatar(
                      radius: 22,
                      backgroundColor: borderColor.withValues(alpha: 0.15),
                      child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'U', style: TextStyle(color: borderColor, fontWeight: FontWeight.bold)),
                    ),
                  ),
                )
              else
                CircleAvatar(
                  radius: 22,
                  backgroundColor: borderColor.withValues(alpha: 0.15),
                  child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'U', style: TextStyle(color: borderColor, fontWeight: FontWeight.bold)),
                ),
              const SizedBox(height: 4),
              Text(level == 0 ? 'YOU' : 'L$level', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: borderColor)),
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              Text(pkg, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: Colors.grey)),
              Text(
                level == 0 ? '৳${comm.toStringAsFixed(0)}' : '+৳${comm.toStringAsFixed(0)}',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.green),
              ),
            ],
          ),
        ),
        if (children.isNotEmpty) ...[
          Container(width: 2, height: 16, color: Colors.blueGrey.shade300),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: children.map((child) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Column(
                  children: [
                    Container(width: 2, height: 14, color: Colors.blueGrey.shade300),
                    _buildTreeNode(child),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }

  Widget _statCard(String label, String value, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
      ),
    );
  }
}
