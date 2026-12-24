import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/api_client.dart';
import '../core/app_toast.dart';
import '../widgets/remote_image.dart';

class UserChatScreen extends StatefulWidget {
  final Map<String, dynamic> friend;
  const UserChatScreen({super.key, required this.friend});

  @override
  State<UserChatScreen> createState() => _UserChatScreenState();
}

class _UserChatScreenState extends State<UserChatScreen> {
  List<dynamic> _messages = [];
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  UploadFile? _attachedImage;
  bool _loading = true;
  bool _sending = false;
  Timer? _pollTimer;

  int get _friendId => (widget.friend['id'] as int?) ?? 0;
  String get _friendName => widget.friend['name']?.toString() ?? 'Friend';

  @override
  void initState() {
    super.initState();
    _load(initial: true);
    _pollTimer = Timer.periodic(const Duration(seconds: 4), (_) => _load());
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({bool initial = false}) async {
    if (initial) setState(() => _loading = true);
    try {
      final res = await ApiClient.get('/social/chat/$_friendId', cacheTtl: Duration.zero);
      if (mounted) {
        final next = (res['messages'] as List?) ?? [];
        final changed = next.length != _messages.length;
        setState(() => _messages = next);
        if (initial || changed) _scrollToBottom();
      }
    } catch (e) {
      if (initial && mounted) {
        AppToast.show(context, type: AppToastType.error, title: 'Chat Error', message: e.toString());
      }
    } finally {
      if (initial && mounted) setState(() => _loading = false);
    }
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
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    setState(() => _attachedImage = UploadFile(name: picked.name.isNotEmpty ? picked.name : 'chat.jpg', bytes: bytes));
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty && _attachedImage == null) return;
    setState(() => _sending = true);
    try {
      await ApiClient.postMultipart(
        '/social/chat/$_friendId',
        fields: text.isNotEmpty ? {'message': text} : null,
        files: _attachedImage != null ? [_attachedImage!] : null,
        fileFieldName: 'image',
      );
      _msgCtrl.clear();
      setState(() => _attachedImage = null);
      await _load();
      _scrollToBottom();
    } catch (e) {
      if (mounted) AppToast.show(context, type: AppToastType.error, title: 'Send Failed', message: e.toString());
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _blockFriend() async {
    try {
      await ApiClient.post('/social/block/$_friendId', {});
      if (mounted) {
        AppToast.show(context, type: AppToastType.warning, title: 'Blocked', message: '$_friendName has been blocked.');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) AppToast.show(context, type: AppToastType.error, title: 'Error', message: e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_friendName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const Text('Live Chat', style: TextStyle(fontSize: 11, color: Colors.greenAccent)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Block User',
            icon: const Icon(Icons.block, color: Colors.redAccent),
            onPressed: _blockFriend,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                    ? const Center(child: Text('Say hello to start chatting!', style: TextStyle(color: Colors.grey)))
                    : ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.all(12),
                        itemCount: _messages.length,
                        itemBuilder: (_, i) {
                          final m = _messages[i] as Map<String, dynamic>;
                          final mine = m['is_mine'] == true;
                          final imgUrl = m['image_url']?.toString() ?? '';
                          final text = m['message']?.toString() ?? '';

                          return Align(
                            alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.76),
                              decoration: BoxDecoration(
                                color: mine ? const Color(0xFF4F46E5) : Colors.grey.shade200,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  if (imgUrl.isNotEmpty) ...[
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: RemoteImage(imgUrl, height: 180, fit: BoxFit.cover),
                                    ),
                                    if (text.isNotEmpty) const SizedBox(height: 6),
                                  ],
                                  if (text.isNotEmpty)
                                    Text(
                                      text,
                                      style: TextStyle(color: mine ? Colors.white : Colors.black87, fontSize: 14),
                                    ),
                                  const SizedBox(height: 3),
                                  Text(
                                    m['created_human']?.toString() ?? '',
                                    style: TextStyle(fontSize: 10, color: mine ? Colors.white70 : Colors.black45),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
          if (_attachedImage != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              color: Colors.indigo.shade50,
              child: Row(
                children: [
                  const Icon(Icons.image, size: 18, color: Colors.indigo),
                  const SizedBox(width: 6),
                  Expanded(child: Text(_attachedImage!.name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))),
                  IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => setState(() => _attachedImage = null)),
                ],
              ),
            ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Colors.grey.shade200))),
              child: Row(
                children: [
                  IconButton(icon: const Icon(Icons.photo_library_outlined, color: Color(0xFF059669)), onPressed: _pickImage),
                  Expanded(
                    child: TextField(
                      controller: _msgCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Type a message...',
                        border: InputBorder.none,
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  IconButton(
                    onPressed: _sending ? null : _send,
                    icon: _sending
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.send, color: Color(0xFF4F46E5)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
