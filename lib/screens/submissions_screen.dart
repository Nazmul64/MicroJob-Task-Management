import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/api_client.dart';

class SubmissionsScreen extends StatefulWidget {
  const SubmissionsScreen({super.key});

  @override
  State<SubmissionsScreen> createState() => _SubmissionsScreenState();
}

class _SubmissionsScreenState extends State<SubmissionsScreen> {
  List<dynamic> _items = [];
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
      await ApiClient.postMultipart(
        '/submissions/$submissionId/resubmit',
        files: [File(img.path)],
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Evidence resubmitted for Admin review!')),
        );
      }
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red.shade700),
        );
      }
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'approved':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      case 'resubmission_required':
        return Colors.orange;
      case 'under_review':
        return Colors.blue;
      default:
        return Colors.amber.shade800;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    return RefreshIndicator(
      onRefresh: _load,
      child: _items.isEmpty
          ? ListView(children: const [Padding(padding: EdgeInsets.all(32), child: Center(child: Text('No submissions yet.')))])
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _items.length,
              itemBuilder: (_, i) {
                final s = _items[i] as Map<String, dynamic>;
                final status = (s['status'] as String?) ?? 'pending';
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(s['task_title'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold))),
                            Chip(
                              label: Text(status.replaceAll('_', ' ').toUpperCase(), style: const TextStyle(fontSize: 11, color: Colors.white)),
                              backgroundColor: _statusColor(status),
                            ),
                          ],
                        ),
                        Text('Code: ${s['submission_code']} • Reward: ৳${(s['requested_reward'] ?? 0).toStringAsFixed(2)}'),
                        if ((s['rejection_reason'] as String?)?.isNotEmpty == true)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text('Admin Note: ${s['rejection_reason']}', style: const TextStyle(color: Colors.red)),
                          ),
                        if (status == 'resubmission_required')
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: FilledButton.icon(
                              onPressed: () => _resubmit(s['id'] as int),
                              icon: const Icon(Icons.upload),
                              label: const Text('Upload New Screenshot'),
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
}
