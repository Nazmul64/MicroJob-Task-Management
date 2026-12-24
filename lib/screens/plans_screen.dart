import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/api_client.dart';
import '../core/app_toast.dart';
import '../widgets/gold_button.dart';
import '../widgets/remote_image.dart';

class PlansScreen extends StatefulWidget {
  const PlansScreen({super.key});

  @override
  State<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends State<PlansScreen> {
  List<dynamic> _plans = [];
  List<dynamic> _activeSubs = [];
  int _combinedDailyLimit = 0;
  List<dynamic> _paymentMethods = [];
  double _walletBalance = 0;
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
        ApiClient.get('/subscriptions/plans'),
        ApiClient.get('/payment-methods'),
        ApiClient.get('/wallet'),
      ]);
      final methods = ((results[1]['payment_methods'] as List?) ?? [])
          .where((m) => (m as Map)['supports_deposit'] == true)
          .toList();
      setState(() {
        _plans = (results[0]['plans'] as List?) ?? [];
        _activeSubs = (results[0]['active_subscriptions'] as List?) ?? [];
        _combinedDailyLimit = ((results[0]['combined_daily_limit'] as num?) ?? 0).toInt();
        _paymentMethods = methods;
        _walletBalance = ((results[2]['available_balance'] as num?) ?? 0).toDouble();
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _buyWithWallet(Map<String, dynamic> plan) async {
    try {
      final res = await ApiClient.post('/subscriptions/purchase-wallet', {
        'subscription_plan_id': plan['id'],
      });
      if (mounted) {
        AppToast.show(
          context,
          type: AppToastType.success,
          title: 'প্যাকেজ অ্যাক্টিভ হয়েছে!',
          message: res['message']?.toString() ?? 'Package activated successfully!',
        );
        _load();
      }
    } catch (e) {
      if (mounted) {
        AppToast.show(
          context,
          type: AppToastType.error,
          title: 'অ্যালার্ট',
          message: e.toString(),
        );
      }
    }
  }

  Future<void> _openPurchaseDialog(Map<String, dynamic> plan) async {
    String selectedCode = _paymentMethods.isNotEmpty
        ? (_paymentMethods.first as Map)['code'].toString()
        : 'manual';
    final txCtrl = TextEditingController();
    final senderCtrl = TextEditingController();
    UploadFile? proofFile;
    bool submitting = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: StatefulBuilder(
          builder: (ctx, setModalState) {
            final selectedMethod = _paymentMethods.cast<Map<String, dynamic>?>().firstWhere(
                  (m) => m?['code'] == selectedCode,
                  orElse: () => null,
                );

            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Subscribe: ${plan['name']} (৳${plan['price_bdt']})',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  if (_paymentMethods.isNotEmpty) ...[
                    DropdownButtonFormField<String>(
                      initialValue: selectedCode,
                      decoration: const InputDecoration(
                        labelText: 'Payment Method (Admin Configured)',
                        border: OutlineInputBorder(),
                      ),
                      items: _paymentMethods.map((raw) {
                        final m = raw as Map<String, dynamic>;
                        return DropdownMenuItem<String>(
                          value: m['code'].toString(),
                          child: Text(m['name'].toString()),
                        );
                      }).toList(),
                      onChanged: (v) => setModalState(() => selectedCode = v ?? selectedCode),
                    ),
                    if (selectedMethod != null &&
                        ((selectedMethod['account_number'] as String?)?.isNotEmpty == true ||
                            (selectedMethod['instructions'] as String?)?.isNotEmpty == true)) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.indigo.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if ((selectedMethod['account_number'] as String?)?.isNotEmpty == true)
                              Text(
                                'Send To: ${selectedMethod['account_number']} ${selectedMethod['account_type'] != null ? '(${selectedMethod['account_type']})' : ''}',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                            if ((selectedMethod['instructions'] as String?)?.isNotEmpty == true)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(selectedMethod['instructions'].toString(), style: const TextStyle(fontSize: 12)),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ] else
                    const Text('No active payment methods configured by Admin.', style: TextStyle(color: Colors.red)),
                  const SizedBox(height: 10),
                  TextField(
                    controller: senderCtrl,
                    decoration: const InputDecoration(labelText: 'Your Sender Number / Account', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: txCtrl,
                    decoration: const InputDecoration(labelText: 'Transaction ID (TrxID)', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
                      if (picked != null) {
                        final bytes = await picked.readAsBytes();
                        setModalState(() => proofFile = UploadFile(name: picked.name.isNotEmpty ? picked.name : 'payment_proof.jpg', bytes: bytes));
                      }
                    },
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: Text(proofFile != null
                        ? 'Screenshot Selected: ${proofFile!.name}'
                        : 'Upload Payment Screenshot (Recommended)'),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: submitting
                        ? null
                        : () async {
                            setModalState(() => submitting = true);
                            try {
                              await ApiClient.postMultipart(
                                '/subscriptions/purchase',
                                fields: {
                                  'subscription_plan_id': plan['id'].toString(),
                                  'payment_method': selectedCode,
                                  'sender_number': senderCtrl.text.trim(),
                                  'transaction_id': txCtrl.text.trim(),
                                },
                                files: proofFile != null ? [proofFile!] : null,
                                fileFieldName: 'payment_proof',
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Payment submitted! Admin will verify and activate shortly.')),
                                );
                              }
                            } catch (e) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(e.toString()), backgroundColor: Colors.red.shade700),
                                );
                              }
                            } finally {
                              if (ctx.mounted) setModalState(() => submitting = false);
                            }
                          },
                    child: submitting
                        ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Text('Submit Payment for Verification'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_activeSubs.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.green.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_activeSubs.length} Active ${_activeSubs.length == 1 ? 'Package' : 'Packages'} • Combined Limit: $_combinedDailyLimit tasks/cycle',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.green.shade900),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _activeSubs.map((raw) {
                      final s = raw as Map<String, dynamic>;
                      return Chip(
                        visualDensity: VisualDensity.compact,
                        backgroundColor: Colors.white,
                        side: BorderSide(color: Colors.green.shade200),
                        label: Text(
                          '✓ ${s['package_name']} (${s['daily_task_limit']} tasks • ${s['remaining_days']}d)',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'You can buy additional packages below to stack more daily task slots.',
                    style: TextStyle(fontSize: 11, color: Colors.green.shade800),
                  ),
                ],
              ),
            ),
          ..._plans.map((raw) {
          final p = raw as Map<String, dynamic>;
          final features = (p['features'] as List?) ?? [];
          final imageUrl = p['image_url'] as String?;
          final price = ((p['price_bdt'] as num?) ?? 0).toDouble();
          final profitPct = ((p['profit_percentage'] as num?) ?? 0).toDouble();
          final profitAmt = ((p['profit_amount'] as num?) ?? 0).toDouble();
          final totalReturn = ((p['total_return_amount'] as num?) ?? price).toDouble();
          final canPayWithWallet = _walletBalance >= price;

          return Card(
            margin: const EdgeInsets.only(bottom: 14),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                          Expanded(child: Text(p['name'] ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
                          Text('৳${price.toStringAsFixed(0)}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.indigo)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text('Validity: ${p['duration_label']} • Daily Limit: ${p['daily_task_limit']} tasks • Resets every ${p['task_reset_hours'] ?? 12}h'),
                      if (((p['per_task_reward'] as num?) ?? 0) > 0) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Per-Task Reward: ৳${((p['per_task_reward'] as num)).toStringAsFixed(0)} (${p['daily_task_limit']} tasks = ৳${((p['daily_earning_amount'] as num?) ?? 0).toStringAsFixed(0)} / cycle)',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.green.shade800),
                        ),
                      ],
                      if (profitPct > 0) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.green.shade200),
                          ),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('Community Bonus (${profitPct.toStringAsFixed(0)}%)', style: TextStyle(color: Colors.green.shade900, fontWeight: FontWeight.w600, fontSize: 12)),
                                  Text('+৳${profitAmt.toStringAsFixed(0)}', style: TextStyle(color: Colors.green.shade800, fontWeight: FontWeight.bold, fontSize: 13)),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('Total Member Benefit (${p['duration_label']})', style: TextStyle(color: Colors.indigo.shade900, fontWeight: FontWeight.bold, fontSize: 12)),
                                  Text('৳${totalReturn.toStringAsFixed(0)}', style: TextStyle(color: Colors.indigo.shade800, fontWeight: FontWeight.bold, fontSize: 14)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                      if ((p['description'] as String?)?.isNotEmpty == true) ...[
                        const SizedBox(height: 6),
                        Text(p['description'], style: const TextStyle(color: Colors.grey, fontSize: 13)),
                      ],
                      const SizedBox(height: 8),
                      ...features.map((f) => Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: Text('✓ ${(f as Map)['label']}', style: const TextStyle(fontSize: 13)),
                          )),
                      const SizedBox(height: 12),
                      if (p['is_current_active'] == true)
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.green.shade800,
                              backgroundColor: Colors.green.shade50,
                              side: BorderSide(color: Colors.green.shade300),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: () {
                              AppToast.show(
                                context,
                                type: AppToastType.warning,
                                title: 'প্যাকেজটি অলরেডি কেনা হয়েছে!',
                                message: '${p['name']} প্যাকেজটি বর্তমানে অ্যাক্টিভ আছে। অনুগ্রহ করে নতুন কোনো প্যাকেজ কিনুন।',
                              );
                            },
                            icon: const Icon(Icons.check_circle),
                            label: const Text('Already Purchased (Active Package)'),
                          ),
                        )
                      else if (canPayWithWallet)
                        SizedBox(
                          width: double.infinity,
                          child: GoldButton(
                            onPressed: () async {
                              final confirmed = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: Text('Buy ${p['name']}?'),
                                  content: Text(
                                    '৳${price.toStringAsFixed(0)} will be deducted from your Wallet Balance (৳${_walletBalance.toStringAsFixed(0)}) and this package will activate immediately.',
                                  ),
                                  actions: [
                                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                                    FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirm & Activate')),
                                  ],
                                ),
                              );
                              if (confirmed == true) {
                                await _buyWithWallet(p);
                              }
                            },
                            icon: Icons.account_balance_wallet,
                            label: 'Buy This Package (From Wallet)',
                          ),
                        )
                      else
                        SizedBox(
                          width: double.infinity,
                          child: GoldButton(
                            onPressed: () => _openPurchaseDialog(p),
                            icon: Icons.add_card_outlined,
                            label: 'Deposit & Buy (Need ৳${(price - _walletBalance).clamp(0, double.infinity).toStringAsFixed(0)} more)',
                          ),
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
    );
  }
}
