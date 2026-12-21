import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../core/api_client.dart';
import '../core/app_toast.dart';
import '../widgets/remote_image.dart';

class SubmissionsScreen extends StatefulWidget {
  const SubmissionsScreen({super.key});

  @override
  State<SubmissionsScreen> createState() => _SubmissionsScreenState();
}

class _SubmissionsScreenState extends State<SubmissionsScreen> {
  List<dynamic> _items = [];
  String _filter = 'all'; // all | pending | approved | resubmission_required | rejected
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ApiClient.get('/submissions');
      if (!mounted) return;
      setState(() => _items = (res['submissions'] as List?) ?? []);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resubmit(int submissionId) async {
    final picker = ImagePicker();
    final img = await picker.pickImage(source: ImageSource.gallery);
    if (img == null) return;
    try {
      final bytes = await img.readAsBytes();
      await ApiClient.postMultipart(
        '/submissions/$submissionId/resubmit',
        files: [UploadFile(name: img.name.isNotEmpty ? img.name : 'resubmit_proof.jpg', bytes: bytes)],
      );
      if (mounted) {
        AppToast.show(context, type: AppToastType.success, title: 'Resubmitted!', message: 'Evidence resubmitted for Admin review.');
      }
      _load();
    } catch (e) {
      if (mounted) {
        AppToast.show(context, type: AppToastType.error, title: 'Failed', message: e.toString());
      }
    }
  }

  String _fmtDate(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    try {
      return DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.parse(iso).toLocal());
    } catch (_) {
      return iso;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final pendingCount = _items.where((s) => ['pending', 'under_review'].contains((s as Map)['status'])).length;
    final approvedCount = _items.where((s) => (s as Map)['status'] == 'approved').length;
    final resubmitCount = _items.where((s) => (s as Map)['status'] == 'resubmission_required').length;
    final rejectedCount = _items.where((s) => (s as Map)['status'] == 'rejected').length;

    final filtered = _items.where((raw) {
      final st = (raw as Map)['status']?.toString() ?? 'pending';
      if (_filter == 'all') return true;
      if (_filter == 'pending') return st == 'pending' || st == 'under_review';
      return st == _filter;
    }).toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          const Text('My Task Submissions', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
          const SizedBox(height: 2),
          const Text('Track review status, preview your uploaded screenshots, and resubmit if requested.', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
          const SizedBox(height: 12),

          // Filter Pills (Exact Website Style)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _filterChip('all', 'All (${_items.length})'),
                _filterChip('pending', 'Pending / Review ($pendingCount)'),
                _filterChip('approved', 'Approved ($approvedCount)'),
                _filterChip('resubmission_required', 'Resubmit Needed ($resubmitCount)'),
                _filterChip('rejected', 'Rejected ($rejectedCount)'),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (filtered.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: Text('No submissions in this category yet.', style: TextStyle(color: Color(0xFF64748B)))),
              ),
            )
          else
            ...filtered.map((raw) {
              final s = raw as Map<String, dynamic>;
              final status = s['status']?.toString() ?? 'pending';
              final isApproved = status == 'approved';
              final isPending = status == 'pending' || status == 'under_review';
              final reward = isApproved
                  ? ((s['approved_reward'] as num?) ?? (s['requested_reward'] as num?) ?? 0).toDouble()
                  : ((s['requested_reward'] as num?) ?? 0).toDouble();
              final evidences = (s['evidences'] as List?) ?? [];

              final pillBg = isApproved
                  ? const Color(0xFFD1FAE5)
                  : (isPending
                      ? const Color(0xFFFEF3C7)
                      : (status == 'resubmission_required' ? const Color(0xFFFFEDD5) : const Color(0xFFFFE4E6)));
              final pillFg = isApproved
                  ? const Color(0xFF047857)
                  : (isPending
                      ? const Color(0xFFB45309)
                      : (status == 'resubmission_required' ? const Color(0xFFC2410C) : const Color(0xFFBE123C)));

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(s['submission_code']?.toString() ?? '', style: const TextStyle(fontSize: 11, fontFamily: 'monospace', color: Color(0xFF64748B))),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(color: pillBg, borderRadius: BorderRadius.circular(99)),
                                      child: Text(
                                        isApproved ? 'Approved' : (isPending ? 'Pending' : status.replaceAll('_', ' ')),
                                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: pillFg),
                                      ),
                                    ),
                                    if (s['reward_credited'] == true)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(color: const Color(0xFFD1FAE5), borderRadius: BorderRadius.circular(99)),
                                        child: const Text('Credited to Wallet', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF047857))),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(s['task_title']?.toString() ?? '', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                                const SizedBox(height: 2),
                                Text(
                                  'Category: ${s['category'] ?? 'General'} • Submitted: ${_fmtDate(s['submitted_at'] as String?)}',
                                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(isApproved ? 'Approved Reward' : 'Expected Reward', style: const TextStyle(fontSize: 9, color: Color(0xFF94A3B8))),
                              Text('৳${reward.toStringAsFixed(2)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                            ],
                          ),
                        ],
                      ),
                      if (evidences.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text('Submitted Proof (${evidences.length})', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: evidences.map((evRaw) {
                            final ev = evRaw as Map<String, dynamic>;
                            final url = ev['url']?.toString() ?? '';
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: RemoteImage(
                                url,
                                width: 84,
                                height: 68,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Container(
                                  width: 84,
                                  height: 68,
                                  color: const Color(0xFFF1F5F9),
                                  child: const Icon(Icons.image_not_supported_outlined, size: 22, color: Colors.grey),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                      if ((s['rejection_reason'] as String?)?.isNotEmpty == true)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text('Admin Note: ${s['rejection_reason']}', style: const TextStyle(fontSize: 12, color: Color(0xFFBE123C), fontWeight: FontWeight.w600)),
                        ),
                      if (status == 'resubmission_required')
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: FilledButton.icon(
                            onPressed: () => _resubmit(s['id'] as int),
                            icon: const Icon(Icons.upload, size: 17),
                            label: const Text('Upload New Screenshot'),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _filterChip(String key, String label) {
    final active = _filter == key;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : const Color(0xFF334155),
          ),
        ),
        selected: active,
        selectedColor: const Color(0xFF4F46E5),
        backgroundColor: Colors.white,
        onSelected: (_) => setState(() => _filter = key),
      ),
    );
  }
}
