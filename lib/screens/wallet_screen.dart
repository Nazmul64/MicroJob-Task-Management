import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/api_client.dart';
import '../core/app_toast.dart';
import '../widgets/remote_image.dart';

class WalletScreen extends StatefulWidget {
  final String? initialAction; // 'deposit' | 'withdraw' | null
  final VoidCallback? onActionConsumed;
  const WalletScreen({super.key, this.initialAction, this.onActionConsumed});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  Map<String, dynamic>? _data;
  bool _loading = true;
  bool _handledInitialAction = false;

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
      if (!_handledInitialAction && widget.initialAction != null && mounted) {
        _handledInitialAction = true;
        final action = widget.initialAction;
        widget.onActionConsumed?.call();
        final methods = (res['payment_methods'] as List?) ?? [];
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          if (action == 'deposit') {
            _openDepositModal(methods);
          } else if (action == 'withdraw') {
            final hasSub = res['has_active_subscription'] == true;
            if (!hasSub) {
              AppToast.show(context, type: AppToastType.warning, title: 'Withdrawal Locked', message: 'Purchase a subscription package first to withdraw your earnings.');
            } else {
              _openWithdrawModal(methods);
            }
          }
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openDepositModal(List<dynamic> methods) async {
    final depositMethods = methods.where((m) => (m as Map)['supports_deposit'] == true).toList();
    if (depositMethods.isEmpty) {
      AppToast.show(context, type: AppToastType.warning, title: 'Unavailable', message: 'No active deposit payment methods configured by Admin.');
      return;
    }

    int selectedId = (depositMethods.first as Map)['id'] as int;
    final amountCtrl = TextEditingController();
    final senderCtrl = TextEditingController();
    final trxCtrl = TextEditingController();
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
            final method = depositMethods.cast<Map<String, dynamic>>().firstWhere((m) => m['id'] == selectedId);
            final curr = (method['currency']?.toString() ?? 'BDT').toUpperCase();
            final isUsdt = curr == 'USDT';
            final account = method['account_number']?.toString() ?? '';
            final payLink = method['payment_link']?.toString() ?? '';
            final inst = method['instructions']?.toString() ?? '';

            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Deposit / Add Money to Wallet', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: selectedId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Payment Method (bKash / Binance / TRC20)', border: OutlineInputBorder()),
                    items: depositMethods.map((raw) {
                      final m = raw as Map<String, dynamic>;
                      final imgUrl = m['image_url']?.toString() ?? '';
                      return DropdownMenuItem<int>(
                        value: m['id'] as int,
                        child: Row(
                          children: [
                            if (imgUrl.isNotEmpty) ...[
                              RemoteImage(imgUrl, width: 22, height: 22, fit: BoxFit.contain, errorBuilder: (_, _, _) => const SizedBox.shrink()),
                              const SizedBox(width: 8),
                            ],
                            Flexible(child: Text(m['name']?.toString() ?? '', overflow: TextOverflow.ellipsis)),
                          ],
                        ),
                      );
                    }).toList(),
                    onChanged: (v) => setModalState(() => selectedId = v ?? selectedId),
                  ),
                  if (account.isNotEmpty || payLink.isNotEmpty || inst.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.indigo.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.indigo.shade100),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (account.isNotEmpty)
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${isUsdt ? 'Binance ID / TRC20:' : 'Send To:'} $account',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.copy, size: 18),
                                  onPressed: () {
                                    Clipboard.setData(ClipboardData(text: account));
                                    AppToast.show(context, type: AppToastType.success, title: 'Copied!', message: 'Payment ID/Address copied.');
                                  },
                                ),
                              ],
                            ),
                          if (payLink.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            FilledButton.tonalIcon(
                              onPressed: () async {
                                final uri = Uri.tryParse(payLink);
                                if (uri != null) {
                                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                                }
                              },
                              icon: const Icon(Icons.open_in_new, size: 16),
                              label: const Text('Open Binance / Payment Link'),
                            ),
                          ],
                          if (inst.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(inst, style: const TextStyle(fontSize: 12)),
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: amountCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: isUsdt ? 'Amount (USDT \$)' : 'Amount (BDT ৳)',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: senderCtrl,
                    decoration: InputDecoration(
                      labelText: isUsdt ? 'Your Binance ID / Sender Wallet' : 'Your Sender Number',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: trxCtrl,
                    decoration: const InputDecoration(labelText: 'Transaction ID / TxID', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
                      if (picked != null) {
                        final bytes = await picked.readAsBytes();
                        setModalState(() => proofFile = UploadFile(name: picked.name.isNotEmpty ? picked.name : 'deposit_proof.jpg', bytes: bytes));
                      }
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
                                AppToast.show(context, type: AppToastType.success, title: 'Deposit Submitted', message: res['message']?.toString() ?? 'Deposit submitted!');
                                _load();
                              }
                            } catch (e) {
                              if (mounted) {
                                AppToast.show(context, type: AppToastType.error, title: 'Deposit Error', message: e.toString());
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
      AppToast.show(context, type: AppToastType.warning, title: 'Unavailable', message: 'No active withdrawal methods configured by Admin.');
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
            final curr = (method['currency']?.toString() ?? 'BDT').toUpperCase();
            final isUsdt = curr == 'USDT';
            final sym = isUsdt ? '\$' : '৳';
            final suffix = isUsdt ? ' USDT' : '';
            final pct = double.tryParse(method['withdrawal_commission_percent']?.toString() ?? '') ?? 0.0;
            final minW = double.tryParse(method['min_withdrawal_amount']?.toString() ?? '');
            final maxW = double.tryParse(method['max_withdrawal_amount']?.toString() ?? '');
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
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Withdrawal Method (bKash / Binance / TRC20)', border: OutlineInputBorder()),
                    items: withdrawMethods.map((raw) {
                      final m = raw as Map<String, dynamic>;
                      final imgUrl = m['image_url']?.toString() ?? '';
                      return DropdownMenuItem<int>(
                        value: m['id'] as int,
                        child: Row(
                          children: [
                            if (imgUrl.isNotEmpty) ...[
                              RemoteImage(imgUrl, width: 22, height: 22, fit: BoxFit.contain, errorBuilder: (_, _, _) => const SizedBox.shrink()),
                              const SizedBox(width: 8),
                            ],
                            Flexible(child: Text(m['name']?.toString() ?? '', overflow: TextOverflow.ellipsis)),
                          ],
                        ),
                      );
                    }).toList(),
                    onChanged: (v) => setModalState(() => selectedId = v ?? selectedId),
                  ),
                  if (minW != null || maxW != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Limits: ${minW != null ? 'Min ৳${minW.toStringAsFixed(0)}' : ''}${(minW != null && maxW != null) ? ' • ' : ''}${maxW != null ? 'Max ৳${maxW.toStringAsFixed(0)}' : ''}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: amountCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setModalState(() {}),
                    decoration: InputDecoration(
                      labelText: isUsdt ? 'Withdraw Amount (USDT \$)' : 'Withdraw Amount (BDT ৳)',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: accountCtrl,
                    decoration: InputDecoration(
                      labelText: isUsdt ? 'Your Binance ID / TRC20 Wallet Address' : 'Your Receiving Account / Number',
                      border: const OutlineInputBorder(),
                    ),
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
                            Text('-$sym${fee.toStringAsFixed(2)}$suffix', style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('You Receive (Net)', style: TextStyle(fontWeight: FontWeight.bold)),
                            Text('$sym${net.toStringAsFixed(2)}$suffix', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 16)),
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
                                AppToast.show(context, type: AppToastType.success, title: 'Withdrawal Requested', message: res['message']?.toString() ?? 'Submitted!');
                                _load();
                              }
                            } catch (e) {
                              if (mounted) {
                                AppToast.show(context, type: AppToastType.error, title: 'Withdrawal Error', message: e.toString());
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
    final curr = d['currency']?.toString() ?? 'BDT';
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
                  Text('Available Wallet Balance ($curr)', style: const TextStyle(color: Colors.white70)),
                  const SizedBox(height: 6),
                  Text(
                    d['available_balance_formatted']?.toString() ?? '৳${(double.tryParse(d['available_balance']?.toString() ?? '') ?? 0).toStringAsFixed(2)}',
                    style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Pending: ${d['pending_earnings_formatted'] ?? '৳0.00'} • Min Withdraw: ${d['min_withdrawal_formatted'] ?? '৳0.00'}',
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
                          label: const Text('Deposit', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white70),
                          ),
                          onPressed: () {
                            if (!hasSub) {
                              AppToast.show(
                                context,
                                type: AppToastType.warning,
                                title: 'Withdrawal Locked',
                                message: 'Purchase a subscription package first to withdraw your free trial earnings.',
                              );
                              return;
                            }
                            if (!canWithdraw) {
                              AppToast.show(
                                context,
                                type: AppToastType.warning,
                                title: 'Minimum Balance Required',
                                message: 'Minimum withdrawal for your package is ${d['min_withdrawal_formatted'] ?? '৳0.00'}.',
                              );
                              return;
                            }
                            _openWithdrawModal(methods);
                          },
                          icon: const Icon(Icons.payments_outlined),
                          label: const Text('Withdraw', style: TextStyle(fontWeight: FontWeight.bold)),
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
              final isUsdt = dep['currency']?.toString() == 'USDT';
              final proofUrl = dep['proof_url']?.toString() ?? '';
              return Card(
                child: ListTile(
                  leading: proofUrl.isNotEmpty
                      ? GestureDetector(
                          onTap: () => showDialog(
                            context: context,
                            builder: (_) => Dialog(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AppBar(
                                    title: const Text('Deposit Screenshot', style: TextStyle(fontSize: 15)),
                                    automaticallyImplyLeading: false,
                                    actions: [IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context))],
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: RemoteImage(proofUrl, height: 340, fit: BoxFit.contain),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: RemoteImage(proofUrl, width: 44, height: 44, fit: BoxFit.cover),
                          ),
                        )
                      : null,
                  title: Text('${dep['payment_method_name']} • ${isUsdt ? '\$${dep['input_amount']} USDT' : '৳${dep['amount']}'}'),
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
              final isUsdt = w['currency']?.toString() == 'USDT';
              return Card(
                child: ListTile(
                  title: Text('${w['payment_method_name']} (${w['account_number']})'),
                  subtitle: Text(isUsdt
                      ? 'Req: \$${w['input_amount']} USDT • Fee: ${w['commission_percent']}%'
                      : 'Req: ৳${w['requested_amount']} • Fee: ${w['commission_percent']}% • Net: ৳${w['net_payable_amount']}'),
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
