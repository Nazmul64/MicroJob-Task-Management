import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../core/api_client.dart';
import '../core/app_toast.dart';
import '../providers/auth_provider.dart';

class KycScreen extends StatefulWidget {
  const KycScreen({super.key});

  @override
  State<KycScreen> createState() => _KycScreenState();
}

class _KycScreenState extends State<KycScreen> {
  Map<String, dynamic>? _data;
  bool _loading = true;
  bool _submitting = false;

  String _category = 'local';
  String _docType = 'nid';
  final _nameCtrl = TextEditingController();
  final _numCtrl = TextEditingController();
  UploadFile? _frontFile;
  UploadFile? _backFile;

  @override
  void initState() {
    super.initState();
    final userName = context.read<AuthProvider>().user?['name']?.toString() ?? '';
    _nameCtrl.text = userName;
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ApiClient.get('/kyc');
      setState(() => _data = res);
    } catch (e) {
      if (mounted) {
        AppToast.show(context, type: AppToastType.error, title: 'Error', message: e.toString());
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickImage(bool isFront) async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked == null) return;
    final upload = UploadFile(name: picked.name.isNotEmpty ? picked.name : 'kyc_doc.jpg', bytes: await picked.readAsBytes());
    setState(() {
      if (isFront) {
        _frontFile = upload;
      } else {
        _backFile = upload;
      }
    });
  }

  Future<void> _submit() async {
    if (_nameCtrl.text.trim().isEmpty || _numCtrl.text.trim().isEmpty) {
      AppToast.show(context, type: AppToastType.warning, title: 'Missing Info', message: 'Please enter your full name and document number.');
      return;
    }
    if (_frontFile == null) {
      AppToast.show(context, type: AppToastType.warning, title: 'Document Required', message: 'Please upload the front/primary image of your document.');
      return;
    }
    if (_docType == 'nid' && _backFile == null) {
      AppToast.show(context, type: AppToastType.warning, title: 'Back Image Required', message: 'Please upload the back side of your NID.');
      return;
    }

    setState(() => _submitting = true);
    try {
      final fields = {
        'applicant_category': _category,
        'document_type': _docType,
        'full_name': _nameCtrl.text.trim(),
        'document_number': _numCtrl.text.trim(),
      };

      final res = await ApiClient.postMultipart(
        '/kyc',
        fields: fields,
        files: [_frontFile!],
        fileFieldName: 'front_image',
        extraFiles: _backFile != null ? {'back_image': _backFile!} : null,
      );

      if (mounted) {
        AppToast.show(
          context,
          type: AppToastType.success,
          title: 'KYC Submitted!',
          message: res['message']?.toString() ?? 'Submitted for Admin review.',
        );
        await context.read<AuthProvider>().init();
        _load();
      }
    } catch (e) {
      if (mounted) {
        AppToast.show(context, type: AppToastType.error, title: 'KYC Error', message: e.toString());
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final verified = _data?['kyc_verified'] == true;
    final status = _data?['kyc_status']?.toString() ?? 'unverified';
    final latest = _data?['latest_submission'] as Map<String, dynamic>?;
    final submissions = (_data?['submissions'] as List?) ?? [];

    return Scaffold(
      appBar: AppBar(title: const Text('KYC & Blue Tick Verification')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (verified)
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.lightBlue.shade50,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.lightBlue.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.verified, color: Colors.blue.shade600, size: 42),
                          const SizedBox(width: 14),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Account Verified — Blue Tick Active!', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                SizedBox(height: 4),
                                Text('Your verified Blue Tick badge is live on Website & Mobile App.', style: TextStyle(fontSize: 12, color: Colors.black87)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (status == 'pending')
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.amber.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('⏳ KYC Pending Admin Review', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 6),
                          Text('Document: ${latest?['document_type_label'] ?? ''} (${latest?['document_number'] ?? ''})'),
                          const SizedBox(height: 4),
                          const Text('Once Admin approves, your account will immediately get the Blue Tick badge.', style: TextStyle(fontSize: 12)),
                        ],
                      ),
                    )
                  else ...[
                    if (status == 'rejected' && latest?['rejection_reason'] != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Text(
                          'Last submission rejected: ${latest!['rejection_reason']}',
                          style: TextStyle(color: Colors.red.shade800, fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                      ),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text('Submit KYC for Blue Tick Badge', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              initialValue: _category,
                              isExpanded: true,
                              decoration: const InputDecoration(labelText: 'Applicant Category', border: OutlineInputBorder()),
                              items: const [
                                DropdownMenuItem(value: 'local', child: Text('Bangladesh / Local (NID Front & Back)')),
                                DropdownMenuItem(value: 'international', child: Text('International (Driving License / Passport)')),
                                DropdownMenuItem(value: 'student', child: Text('Student (Birth Certificate)')),
                              ],
                              onChanged: (v) {
                                setState(() {
                                  _category = v ?? 'local';
                                  if (_category == 'local') _docType = 'nid';
                                  if (_category == 'international') _docType = 'passport';
                                  if (_category == 'student') _docType = 'birth_certificate';
                                });
                              },
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              initialValue: _docType,
                              isExpanded: true,
                              decoration: const InputDecoration(labelText: 'Document Type', border: OutlineInputBorder()),
                              items: const [
                                DropdownMenuItem(value: 'nid', child: Text('National ID (NID)')),
                                DropdownMenuItem(value: 'driving_license', child: Text('Driving License')),
                                DropdownMenuItem(value: 'passport', child: Text('Passport')),
                                DropdownMenuItem(value: 'birth_certificate', child: Text('Birth Certificate (Student)')),
                              ],
                              onChanged: (v) => setState(() => _docType = v ?? 'nid'),
                            ),
                            const SizedBox(height: 12),
                            TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Full Name (as on document)', border: OutlineInputBorder())),
                            const SizedBox(height: 12),
                            TextField(controller: _numCtrl, decoration: const InputDecoration(labelText: 'Document Number', border: OutlineInputBorder())),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: () => _pickImage(true),
                              icon: const Icon(Icons.upload_file),
                              label: Text(_frontFile != null
                                  ? 'Front Image Attached ✓'
                                  : (_docType == 'nid'
                                      ? 'Upload NID Front Part *'
                                      : 'Upload Document Front / Main Image *')),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              onPressed: () => _pickImage(false),
                              icon: const Icon(Icons.flip_to_back),
                              label: Text(_backFile != null
                                  ? 'Back Image Attached ✓'
                                  : (_docType == 'nid'
                                      ? 'Upload NID Back Part *'
                                      : 'Upload Back / Additional Image (Optional)')),
                            ),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(backgroundColor: Colors.blue.shade600, padding: const EdgeInsets.symmetric(vertical: 14)),
                              onPressed: _submitting ? null : _submit,
                              icon: const Icon(Icons.verified_user),
                              label: _submitting
                                  ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                  : const Text('Submit KYC Verification'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (submissions.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    const Text('Submission History', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    ...submissions.map((raw) {
                      final s = raw as Map<String, dynamic>;
                      return Card(
                        child: ListTile(
                          title: Text('${s['document_type_label']} — ${s['document_number']}'),
                          subtitle: s['rejection_reason'] != null ? Text('Reason: ${s['rejection_reason']}', style: const TextStyle(color: Colors.red)) : null,
                          trailing: Chip(label: Text(s['status'].toString().toUpperCase(), style: const TextStyle(fontSize: 11))),
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
    );
  }
}
