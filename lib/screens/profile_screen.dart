import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../core/api_client.dart';
import '../core/app_toast.dart';
import '../providers/auth_provider.dart';
import '../widgets/remote_image.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  UploadFile? _newAvatar;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user ?? {};
    _nameCtrl.text = user['name']?.toString() ?? '';
    _emailCtrl.text = user['email']?.toString() ?? '';
    _phoneCtrl.text = user['phone']?.toString() ?? '';
  }

  Future<void> _pickAvatar() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked != null) {
      final bytes = await picked.readAsBytes();
      setState(() => _newAvatar = UploadFile(name: picked.name.isNotEmpty ? picked.name : 'avatar.jpg', bytes: bytes));
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final fields = <String, String>{
        'name': _nameCtrl.text.trim(),
        'email': _emailCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim(),
      };
      if (_passCtrl.text.trim().length >= 6) {
        fields['new_password'] = _passCtrl.text.trim();
      }

      await ApiClient.postMultipart(
        '/auth/profile',
        fields: fields,
        files: _newAvatar != null ? [_newAvatar!] : null,
        fileFieldName: 'avatar',
      );
      if (mounted) {
        await context.read<AuthProvider>().init();
        if (!mounted) return;
        _passCtrl.clear();
        setState(() => _newAvatar = null);
        AppToast.show(context, type: AppToastType.success, title: 'Saved!', message: 'Profile, email & picture updated successfully.');
      }
    } catch (e) {
      if (mounted) {
        AppToast.show(context, type: AppToastType.error, title: 'Update Failed', message: e.toString());
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteAccountDialog() async {
    final pwdCtrl = TextEditingController();
    bool deleting = false;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Delete Account', style: TextStyle(color: Colors.redAccent)),
          content: SizedBox(
            width: 300,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'This will permanently delete your account and sign you out. Enter your current password to confirm:',
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: pwdCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Current Password',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
              onPressed: deleting
                  ? null
                  : () async {
                      if (pwdCtrl.text.trim().isEmpty) return;
                      setDlg(() => deleting = true);
                      try {
                        final res = await ApiClient.post('/auth/delete-account', {'password': pwdCtrl.text});
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          AppToast.show(context, type: AppToastType.warning, title: 'Account Deleted', message: res['message']?.toString() ?? 'Account permanently deleted.');
                          await context.read<AuthProvider>().logout();
                          if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
                        }
                      } catch (e) {
                        if (mounted) AppToast.show(context, type: AppToastType.error, title: 'Failed', message: e.toString());
                      } finally {
                        if (ctx.mounted) setDlg(() => deleting = false);
                      }
                    },
              child: const Text('Delete Permanently'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final avatarUrl = auth.user?['avatar_url'] as String?;

    return Scaffold(
      appBar: AppBar(title: const Text('Edit Profile')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: GestureDetector(
                    onTap: _pickAvatar,
                    child: Stack(
                      children: [
                        if (_newAvatar != null)
                          ClipOval(
                            child: Image.memory(_newAvatar!.bytes, width: 88, height: 88, fit: BoxFit.cover),
                          )
                        else if (avatarUrl != null && avatarUrl.isNotEmpty)
                          ClipOval(
                            child: RemoteImage(
                              avatarUrl,
                              width: 88,
                              height: 88,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => CircleAvatar(
                                radius: 44,
                                backgroundColor: const Color(0xFF0F172A),
                                child: Text(
                                  _nameCtrl.text.isNotEmpty ? _nameCtrl.text[0].toUpperCase() : 'U',
                                  style: const TextStyle(fontSize: 28, color: Colors.white, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          )
                        else
                          CircleAvatar(
                            radius: 44,
                            backgroundColor: const Color(0xFF0F172A),
                            child: Text(
                              _nameCtrl.text.isNotEmpty ? _nameCtrl.text[0].toUpperCase() : 'U',
                              style: const TextStyle(fontSize: 28, color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                          ),
                        const Positioned(
                          right: 0,
                          bottom: 0,
                          child: CircleAvatar(
                            radius: 14,
                            backgroundColor: Color(0xFF059669),
                            child: Icon(Icons.camera_alt, size: 15, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                if (auth.isKycVerified)
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0F2FE),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: const Color(0xFF38BDF8)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.verified, color: Color(0xFF0284C7), size: 16),
                          SizedBox(width: 4),
                          Text('Verified', style: TextStyle(color: Color(0xFF0369A1), fontSize: 12, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                const Center(child: Text('Tap photo to change picture', style: TextStyle(fontSize: 12, color: Colors.grey))),
                const SizedBox(height: 20),
                TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Full Name', border: OutlineInputBorder())),
                const SizedBox(height: 14),
                TextField(controller: _emailCtrl, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email Address', border: OutlineInputBorder())),
                const SizedBox(height: 14),
                TextField(controller: _phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone Number', border: OutlineInputBorder())),
                const SizedBox(height: 14),
                TextField(controller: _passCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'New Password (Optional, min 6 chars)', border: OutlineInputBorder())),
                const SizedBox(height: 20),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0F172A),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Save Profile Changes'),
                ),
                const SizedBox(height: 24),
                const Divider(),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                    side: const BorderSide(color: Colors.redAccent),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: _deleteAccountDialog,
                  icon: const Icon(Icons.delete_forever_outlined, size: 19),
                  label: const Text('Delete Account Permanently', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
