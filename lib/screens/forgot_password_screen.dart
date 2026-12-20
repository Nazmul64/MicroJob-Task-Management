import 'package:flutter/material.dart';
import '../core/api_client.dart';
import '../core/app_toast.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _identifierCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _otpSent = false;
  bool _submitting = false;
  String _resolvedEmail = '';

  Future<void> _sendOtp() async {
    if (_identifierCtrl.text.trim().isEmpty) {
      AppToast.show(context, type: AppToastType.warning, title: 'Required', message: 'Enter your email or phone number.');
      return;
    }
    setState(() => _submitting = true);
    try {
      final res = await ApiClient.post(
        '/auth/forgot-password',
        {'identifier': _identifierCtrl.text.trim()},
        withAuth: false,
      );
      if (mounted) {
        setState(() {
          _otpSent = true;
          _resolvedEmail = res['email']?.toString() ?? _identifierCtrl.text.trim();
        });
        AppToast.show(context, type: AppToastType.success, title: 'Code Sent', message: res['message']?.toString() ?? 'Check your email for the 6-digit OTP.');
      }
    } catch (e) {
      if (mounted) {
        AppToast.show(context, type: AppToastType.error, title: 'Error', message: e.toString());
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _resetPassword() async {
    setState(() => _submitting = true);
    try {
      final res = await ApiClient.post(
        '/auth/reset-password',
        {
          'email': _resolvedEmail,
          'otp': _otpCtrl.text.trim(),
          'password': _passCtrl.text,
          'password_confirmation': _confirmCtrl.text,
        },
        withAuth: false,
      );
      if (mounted) {
        AppToast.show(context, type: AppToastType.success, title: 'Password Updated', message: res['message']?.toString() ?? 'Please sign in with your new password.');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        AppToast.show(context, type: AppToastType.error, title: 'Reset Failed', message: e.toString());
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Forgot Password')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _otpSent ? 'Enter Reset Code' : 'Recover Your Account',
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _otpSent
                          ? 'Enter the 6-digit OTP sent to $_resolvedEmail and set a new password.'
                          : 'Enter your registered email or phone number to receive a 6-digit verification code.',
                      style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 20),
                    if (!_otpSent) ...[
                      TextField(
                        controller: _identifierCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Email or Phone Number',
                          prefixIcon: Icon(Icons.alternate_email),
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 18),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF0F172A),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: _submitting ? null : _sendOtp,
                        child: _submitting
                            ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Text('Send 6-Digit Reset Code'),
                      ),
                    ] else ...[
                      TextField(
                        controller: _otpCtrl,
                        maxLength: 6,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: '6-Digit Reset Code (OTP)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _passCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'New Password (min 6 chars)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _confirmCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Confirm New Password',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 18),
                      FilledButton(
                        style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                        onPressed: _submitting ? null : _resetPassword,
                        child: _submitting
                            ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Text('Reset Password'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
