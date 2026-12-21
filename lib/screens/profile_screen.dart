import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../core/api_client.dart';
import '../core/app_toast.dart';
import '../providers/auth_provider.dart';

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
                        CircleAvatar(
                          radius: 44,
                          backgroundColor: const Color(0xFF0F172A),
                          backgroundImage: _newAvatar != null
                              ? MemoryImage(_newAvatar!.bytes) as ImageProvider
                              : (avatarUrl != null && avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null),
                          child: (_newAvatar == null && (avatarUrl == null || avatarUrl.isEmpty))
                              ? Text(
                                  _nameCtrl.text.isNotEmpty ? _nameCtrl.text[0].toUpperCase() : 'U',
                                  style: const TextStyle(fontSize: 28, color: Colors.white, fontWeight: FontWeight.bold),
                                )
                              : null,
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}
