import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/api_client.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  Map<String, dynamic>? _data;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ApiClient.get('/wallet');
      setState(() => _data = res);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openDepositModal(List<dynamic> methods) async {
    final depositMethods = methods.where((m) => (m as Map)['supports_deposit'] == true).toList();
    if (depositMethods.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No active deposit payment methods configured by Admin.')),
      );
      return;
    }

    int selectedId = (depositMethods.first as Map)['id'] as int;
    final amountCtrl = TextEditingController();
    final senderCtrl = TextEditingController();
    final trxCtrl = TextEditingController();
    File? proofFile;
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
            final method = depositMethods.cast<Map<String, dynamic>>().firstWhere((m) => m['id'] == selectedId);
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Deposit / Add Money to Wallet', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: selectedId,
                    decoration: const InputDecoration(labelText: 'Payment Method', border: OutlineInputBorder()),
                    items: depositMethods.map((raw) {
                      final m = raw as Map<String, dynamic>;
                      return DropdownMenuItem<int>(value: m['id'] as int, child: Text(m['name'].toString()));
                    }).toList(),
                    onChanged: (v) => setModalState(() => selectedId = v ?? selectedId),
                  ),
                  if ((method['account_number'] as String?)?.isNotEmpty == true) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: Colors.indigo.shade50, borderRadius: BorderRadius.circular(8)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Send To: ${method['account_number']} ${method['account_type'] != null ? '(${method['account_type']})' : ''}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          if ((method['instructions'] as String?)?.isNotEmpty == true)
                            Text(method['instructions'].toString(), style: const TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Amount (BDT)', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: senderCtrl,
                    decoration: const InputDecoration(labelText: 'Your Sender Number', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: trxCtrl,
                    decoration: const InputDecoration(labelText: 'Transaction ID (TrxID)', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
                      if (picked != null) setModalState(() => proofFile = File(picked.path));
                    },
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(proofFile != null ? 'Screenshot Attached ✓' : 'Upload Payment Screenshot'),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: submitting
                        ? null
                        : () async {
                            setModalState(() => submitting = true);
                            try {
                              final res = await ApiClient.postMultipart(
                                '/wallet/deposit',
                                fields: {
                                  'payment_method_id': selectedId.toString(),
                                  'amount': amountCtrl.text.trim(),
                                  'sender_number': senderCtrl.text.trim(),
                                  'transaction_id': trxCtrl.text.trim(),
                                },
                                files: proofFile != null ? [proofFile!] : null,
                                fileFieldName: 'payment_proof',
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(res['message']?.toString() ?? 'Deposit submitted!'), backgroundColor: Colors.green.shade700),
                                );
                                _load();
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
                    child: const Text('Submit Deposit for Approval'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _openWithdrawModal(List<dynamic> methods) async {
    final withdrawMethods = methods.where((m) => (m as Map)['supports_withdrawal'] == true).toList();
    if (withdrawMethods.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No active withdrawal methods configured by Admin.')),
      );
      return;
    }

    int selectedId = (withdrawMethods.first as Map)['id'] as int;
    final amountCtrl = TextEditingController();
    final accountCtrl = TextEditingController();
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
            final method = withdrawMethods.cast<Map<String, dynamic>>().firstWhere((m) => m['id'] == selectedId);
            final pct = ((method['withdrawal_commission_percent'] as num?) ?? 0).toDouble();
            final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
            final fee = (amt * pct) / 100;
            final net = (amt - fee).clamp(0, double.infinity);

            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Withdraw Money', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: selectedId,
                    decoration: const InputDecoration(labelText: 'Withdrawal Method', border: OutlineInputBorder()),
                    items: withdrawMethods.map((raw) {
                      final m = raw as Map<String, dynamic>;
                      return DropdownMenuItem<int>(
                        value: m['id'] as int,
                        child: Text('${m['name']} (${m['withdrawal_commission_percent']}% Fee)'),
                      );
                    }).toList(),
                    onChanged: (v) => setModalState(() => selectedId = v ?? selectedId),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setModalState(() {}),
                    decoration: const InputDecoration(labelText: 'Withdraw Amount (BDT)', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: accountCtrl,
                    decoration: const InputDecoration(labelText: 'Your Receiving Account / Number', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(8)),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Commission (${pct.toStringAsFixed(1)}%)'),
                            Text('-৳${fee.toStringAsFixed(2)}', style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('You Receive (Net)', style: TextStyle(fontWeight: FontWeight.bold)),
                            Text('৳${net.toStringAsFixed(2)}', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 16)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: submitting
                        ? null
                        : () async {
                            setModalState(() => submitting = true);
                            try {
                              final res = await ApiClient.post('/wallet/withdraw', {
                                'payment_method_id': selectedId,
                                'amount': double.tryParse(amountCtrl.text.trim()) ?? 0,
                                'account_number': accountCtrl.text.trim(),
                              });
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(res['message']?.toString() ?? 'Withdrawal submitted!'), backgroundColor: Colors.green.shade700),
                                );
                                _load();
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
                    child: const Text('Submit Withdrawal Request'),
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
    final d = _data ?? {};
    final txs = (d['transactions'] as List?) ?? [];
    final deposits = (d['deposits'] as List?) ?? [];
    final withdrawals = (d['withdrawals'] as List?) ?? [];
    final methods = (d['payment_methods'] as List?) ?? [];
    final hasSub = d['has_active_subscription'] == true;
    final canWithdraw = d['can_withdraw'] == true;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!hasSub) ...[
            Card(
              color: Colors.amber.shade50,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  d['withdrawal_locked_reason']?.toString() ??
                      'Withdrawal is locked on Free Trial. Purchase a subscription package to withdraw your earnings.',
                  style: TextStyle(color: Colors.amber.shade900, fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Card(
            color: Colors.green.shade700,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Available Wallet Balance', style: TextStyle(color: Colors.white70)),
                  const SizedBox(height: 6),
                  Text(
                    '৳${((d['available_balance'] as num?) ?? 0).toStringAsFixed(2)}',
                    style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Pending Earnings: ৳${((d['pending_earnings'] as num?) ?? 0).toStringAsFixed(2)} • Min Withdrawal: ৳${((d['min_withdrawal_eligibility'] as num?) ?? 0).toStringAsFixed(2)}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.green.shade800),
                          onPressed: () => _openDepositModal(methods),
                          icon: const Icon(Icons.add_circle_outline),
                          label: const Text('Add Money'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white70),
                          ),
                          onPressed: canWithdraw ? () => _openWithdrawModal(methods) : null,
                          icon: const Icon(Icons.payments_outlined),
                          label: const Text('Withdraw'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (deposits.isNotEmpty) ...[
            const Text('My Deposit History', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            ...deposits.take(10).map((raw) {
              final dep = raw as Map<String, dynamic>;
              return Card(
                child: ListTile(
                  title: Text('${dep['payment_method_name']} • ৳${dep['amount']}'),
                  subtitle: Text('${dep['deposit_code']} • TrxID: ${dep['transaction_id']}'),
                  trailing: Chip(label: Text(dep['status'].toString().toUpperCase(), style: const TextStyle(fontSize: 11))),
                ),
              );
            }),
            const SizedBox(height: 14),
          ],
          if (withdrawals.isNotEmpty) ...[
            const Text('My Withdrawal History', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            ...withdrawals.take(10).map((raw) {
              final w = raw as Map<String, dynamic>;
              return Card(
                child: ListTile(
                  title: Text('${w['payment_method_name']} (${w['account_number']})'),
                  subtitle: Text('Req: ৳${w['requested_amount']} • Fee: ${w['commission_percent']}% • Net: ৳${w['net_payable_amount']}'),
                  trailing: Chip(label: Text(w['status'].toString().toUpperCase(), style: const TextStyle(fontSize: 11))),
                ),
              );
            }),
            const SizedBox(height: 14),
          ],
          const Text('Transaction Ledger', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (txs.isEmpty)
            const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No wallet transactions yet.'))),
          ...txs.map((raw) {
            final tx = raw as Map<String, dynamic>;
            final isCredit = tx['direction'] == 'credit';
            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: isCredit ? Colors.green.shade50 : Colors.red.shade50,
                  child: Icon(isCredit ? Icons.arrow_downward : Icons.arrow_upward, color: isCredit ? Colors.green : Colors.red),
                ),
                title: Text(tx['description'] ?? ''),
                subtitle: Text('Balance after: ৳${tx['balance_after']}'),
                trailing: Text(
                  '${isCredit ? '+' : '-'}৳${tx['amount']}',
                  style: TextStyle(fontWeight: FontWeight.bold, color: isCredit ? Colors.green : Colors.red),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
