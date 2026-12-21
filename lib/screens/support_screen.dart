import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/api_client.dart';
import '../core/app_toast.dart';
import '../widgets/remote_image.dart';

class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  List<dynamic> _channels = [];
  List<dynamic> _messages = [];
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  UploadFile? _attachedImage;
  bool _loading = true;
  bool _sending = false;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _loadAll();
    _pollTimer = Timer.periodic(const Duration(seconds: 8), (_) => _loadMessagesSilent());
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        ApiClient.get('/support/channels', withAuth: false).catchError((_) => <String, dynamic>{'channels': []}),
        ApiClient.get('/support/messages').catchError((_) => <String, dynamic>{'messages': []}),
      ]);
      if (mounted) {
        setState(() {
          _channels = (results[0]['channels'] as List?) ?? [];
          _messages = (results[1]['messages'] as List?) ?? [];
        });
        _scrollToBottom();
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMessagesSilent() async {
    try {
      final res = await ApiClient.get('/support/messages');
      if (mounted) {
        setState(() => _messages = (res['messages'] as List?) ?? []);
      }
    } catch (_) {}
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
      }
    });
  }

  Future<void> _pickImage() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked != null) {
      final bytes = await picked.readAsBytes();
      setState(() => _attachedImage = UploadFile(name: picked.name.isNotEmpty ? picked.name : 'chat_image.jpg', bytes: bytes));
    }
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty && _attachedImage == null) {
      AppToast.show(context, type: AppToastType.warning, title: 'Empty Message', message: 'Please write a message or attach a screenshot.');
      return;
    }

    setState(() => _sending = true);
    try {
      await ApiClient.postMultipart(
        '/support/messages',
        fields: text.isNotEmpty ? {'message': text} : null,
        files: _attachedImage != null ? [_attachedImage!] : null,
        fileFieldName: 'image',
      );
      _msgCtrl.clear();
      setState(() => _attachedImage = null);
      await _loadMessagesSilent();
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        AppToast.show(context, type: AppToastType.error, title: 'Send Failed', message: e.toString());
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Color _platformColor(String platform) {
    switch (platform) {
      case 'telegram':
        return Colors.lightBlue.shade700;
      case 'whatsapp':
        return Colors.green.shade700;
      case 'facebook':
        return Colors.blue.shade800;
      default:
        return Colors.indigo.shade700;
    }
  }

  IconData _platformIcon(String platform) {
    switch (platform) {
      case 'telegram':
        return Icons.send;
      case 'whatsapp':
        return Icons.chat;
      case 'facebook':
        return Icons.facebook;
      case 'phone':
        return Icons.call;
      case 'email':
        return Icons.email;
      default:
        return Icons.support_agent;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Customer Support & Live Chat'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadAll),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Admin-configured Telegram / WhatsApp channels
                if (_channels.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                    color: Colors.white,
                    child: SizedBox(
                      height: 46,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _channels.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final ch = _channels[i] as Map<String, dynamic>;
                          final p = ch['platform']?.toString() ?? 'other';
                          return ActionChip(
                            avatar: Icon(_platformIcon(p), size: 16, color: _platformColor(p)),
                            label: Text(ch['label']?.toString() ?? p, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            side: BorderSide(color: _platformColor(p).withValues(alpha: 0.35)),
                            onPressed: () async {
                              final uri = Uri.tryParse(ch['url']?.toString() ?? '');
                              if (uri != null) {
                                await launchUrl(uri, mode: LaunchMode.externalApplication);
                              }
                            },
                          );
                        },
                      ),
                    ),
                  ),
                const Divider(height: 1),

                // Live Chat Messages List
                Expanded(
                  child: _messages.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'No messages yet.\nSend a message or screenshot to chat live with Support!',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey),
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: _scrollCtrl,
                          padding: const EdgeInsets.all(14),
                          itemCount: _messages.length,
                          itemBuilder: (_, i) {
                            final m = _messages[i] as Map<String, dynamic>;
                            final isUser = m['sender_role'] == 'user';
                            final imgUrl = m['image_url'] as String?;
                            final txt = m['message'] as String?;
                            return Align(
                              alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isUser ? const Color(0xFF059669) : Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: isUser ? null : Border.all(color: Colors.grey.shade200),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (imgUrl != null && imgUrl.isNotEmpty) ...[
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: RemoteImage(imgUrl, fit: BoxFit.contain),
                                      ),
                                      if (txt != null && txt.isNotEmpty) const SizedBox(height: 6),
                                    ],
                                    if (txt != null && txt.isNotEmpty)
                                      Text(
                                        txt,
                                        style: TextStyle(color: isUser ? Colors.white : Colors.black87, fontSize: 14),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),

                // Input Bar
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border(top: BorderSide(color: Colors.grey.shade200)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_attachedImage != null)
                        Row(
                          children: [
                            const Icon(Icons.image, size: 16, color: Color(0xFF059669)),
                            const SizedBox(width: 6),
                            const Expanded(child: Text('Screenshot attached ✓', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF059669)))),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.close, size: 16),
                              onPressed: () => setState(() => _attachedImage = null),
                            ),
                          ],
                        ),
                      Row(
                        children: [
                          IconButton(
                            onPressed: _pickImage,
                            icon: const Icon(Icons.photo_camera_outlined, color: Color(0xFF059669)),
                            tooltip: 'Attach Screenshot',
                          ),
                          Expanded(
                            child: TextField(
                              controller: _msgCtrl,
                              decoration: const InputDecoration(
                                hintText: 'Type your message...',
                                border: OutlineInputBorder(),
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: _sending ? null : _send,
                            child: _sending
                                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : const Icon(Icons.send, size: 18),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
