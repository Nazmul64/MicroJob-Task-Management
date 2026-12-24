import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/api_client.dart';
import '../core/app_toast.dart';
import '../providers/auth_provider.dart';
import '../widgets/remote_image.dart';
import 'friends_screen.dart';

class SocialFeedScreen extends StatefulWidget {
  final bool embedded;
  const SocialFeedScreen({super.key, this.embedded = false});

  @override
  State<SocialFeedScreen> createState() => _SocialFeedScreenState();
}

class _SocialFeedScreenState extends State<SocialFeedScreen> {
  List<dynamic> _posts = [];
  bool _postsEnabled = true;
  bool _imagePostsEnabled = true;
  bool _loading = true;
  bool _posting = false;
  final _contentCtrl = TextEditingController();
  UploadFile? _selectedImage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _contentCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ApiClient.get('/social/posts', cacheTtl: Duration.zero);
      if (mounted) {
        setState(() {
          _posts = (res['posts'] as List?) ?? [];
          _postsEnabled = res['social_posts_enabled'] != false;
          _imagePostsEnabled = res['social_image_posts_enabled'] != false;
        });
      }
    } catch (e) {
      if (mounted) {
        AppToast.show(context, type: AppToastType.error, title: 'Feed Error', message: e.toString());
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickPhoto() async {
    if (!_imagePostsEnabled) {
      AppToast.show(context, type: AppToastType.warning, title: 'Disabled', message: 'Image posting is currently disabled by Admin.');
      return;
    }
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    setState(() {
      _selectedImage = UploadFile(name: picked.name.isNotEmpty ? picked.name : 'post.jpg', bytes: bytes);
    });
  }

  Future<void> _publishPost() async {
    final text = _contentCtrl.text.trim();
    if (text.isEmpty && _selectedImage == null) {
      AppToast.show(context, type: AppToastType.warning, title: 'Empty Post', message: 'Please write something or choose a photo.');
      return;
    }

    setState(() => _posting = true);
    try {
      await ApiClient.postMultipart(
        '/social/posts',
        fields: text.isNotEmpty ? {'content': text} : null,
        files: (_imagePostsEnabled && _selectedImage != null) ? [_selectedImage!] : null,
        fileFieldName: 'image',
      );
      _contentCtrl.clear();
      setState(() => _selectedImage = null);
      if (mounted) {
        AppToast.show(context, type: AppToastType.success, title: 'Published!', message: 'Your post is now live on the Community Feed.');
      }
      await _load();
    } catch (e) {
      if (mounted) {
        AppToast.show(context, type: AppToastType.error, title: 'Post Failed', message: e.toString());
      }
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  Future<void> _editPostDialog(Map<String, dynamic> post) async {
    final ctrl = TextEditingController(text: post['content']?.toString() ?? '');
    final existingImageUrl = post['image_url']?.toString() ?? '';
    UploadFile? replacementImage;
    bool removeExistingImage = false;
    bool saving = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Edit Post'),
          content: SizedBox(
            width: 300,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: ctrl,
                    maxLines: 4,
                    minLines: 2,
                    decoration: const InputDecoration(
                      hintText: 'Update your post...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (replacementImage != null) ...[
                    Stack(
                      alignment: Alignment.topRight,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.memory(replacementImage!.bytes, height: 150, width: 300, fit: BoxFit.cover),
                        ),
                        IconButton(
                          onPressed: () => setDlg(() => replacementImage = null),
                          icon: const CircleAvatar(radius: 13, backgroundColor: Colors.black54, child: Icon(Icons.close, size: 15, color: Colors.white)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ] else if (existingImageUrl.isNotEmpty && !removeExistingImage) ...[
                    Stack(
                      alignment: Alignment.topRight,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: RemoteImage(existingImageUrl, height: 150, width: 300, fit: BoxFit.cover),
                        ),
                        IconButton(
                          tooltip: 'Remove Photo',
                          onPressed: () => setDlg(() => removeExistingImage = true),
                          icon: const CircleAvatar(radius: 13, backgroundColor: Colors.redAccent, child: Icon(Icons.delete_outline, size: 15, color: Colors.white)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (_imagePostsEnabled)
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
                        if (picked == null) return;
                        final bytes = await picked.readAsBytes();
                        setDlg(() {
                          replacementImage = UploadFile(name: picked.name.isNotEmpty ? picked.name : 'post.jpg', bytes: bytes);
                          removeExistingImage = false;
                        });
                      },
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: Text(
                        replacementImage != null || (existingImageUrl.isNotEmpty && !removeExistingImage)
                            ? 'Change Photo'
                            : 'Add Photo',
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      setDlg(() => saving = true);
                      try {
                        final fields = <String, String>{'content': ctrl.text.trim()};
                        if (removeExistingImage && replacementImage == null) {
                          fields['remove_image'] = '1';
                        }
                        await ApiClient.postMultipart(
                          '/social/posts/${post['id']}/update',
                          fields: fields,
                          files: replacementImage != null ? [replacementImage!] : null,
                          fileFieldName: 'image',
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          AppToast.show(context, type: AppToastType.success, title: 'Updated!', message: 'Your post has been updated.');
                          _load();
                        }
                      } catch (e) {
                        if (mounted) AppToast.show(context, type: AppToastType.error, title: 'Error', message: e.toString());
                      } finally {
                        if (ctx.mounted) setDlg(() => saving = false);
                      }
                    },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleLike(Map<String, dynamic> post) async {
    try {
      final res = await ApiClient.post('/social/posts/${post['id']}/like', {});
      setState(() {
        post['is_liked'] = res['is_liked'] == true;
        post['likes_count'] = res['likes_count'] ?? post['likes_count'];
      });
    } catch (_) {}
  }

  /// Facebook-style Share Sheet: Share to Feed (Repost with caption), WhatsApp, Facebook, Telegram, Copy Link
  Future<void> _openShareSheet(Map<String, dynamic> post) async {
    final captionCtrl = TextEditingController();
    bool sharing = false;
    final postText = (post['content']?.toString() ?? 'Check out this post!').trim();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.only(
            left: 18,
            right: 18,
            top: 16,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Share Post', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
              TextField(
                controller: captionCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'Say something about this post (optional)...',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1877F2), padding: const EdgeInsets.symmetric(vertical: 12)),
                onPressed: sharing
                    ? null
                    : () async {
                        setModal(() => sharing = true);
                        try {
                          final res = await ApiClient.post('/social/posts/${post['id']}/share', {
                            'repost_to_feed': true,
                            'caption': captionCtrl.text.trim(),
                          });
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            setState(() => post['shares_count'] = res['shares_count'] ?? ((post['shares_count'] as int?) ?? 0) + 1);
                            AppToast.show(context, type: AppToastType.success, title: 'Shared!', message: 'Shared to your Community Feed!');
                            _load();
                          }
                        } catch (e) {
                          if (mounted) AppToast.show(context, type: AppToastType.error, title: 'Error', message: e.toString());
                        } finally {
                          if (ctx.mounted) setModal(() => sharing = false);
                        }
                      },
                icon: const Icon(Icons.repeat_rounded),
                label: const Text('Share Now to Feed', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 14),
              const Text('Send via', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.grey)),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _shareChannelBtn(Icons.chat, 'WhatsApp', const Color(0xFF25D366), () async {
                    final res = await ApiClient.post('/social/posts/${post['id']}/share', {});
                    final url = res['share_url']?.toString() ?? '';
                    if (mounted) setState(() => post['shares_count'] = res['shares_count'] ?? post['shares_count']);
                    if (ctx.mounted) Navigator.pop(ctx);
                    final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent('$postText $url')}');
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }),
                  _shareChannelBtn(Icons.facebook, 'Facebook', const Color(0xFF1877F2), () async {
                    final res = await ApiClient.post('/social/posts/${post['id']}/share', {});
                    final url = res['share_url']?.toString() ?? '';
                    if (mounted) setState(() => post['shares_count'] = res['shares_count'] ?? post['shares_count']);
                    if (ctx.mounted) Navigator.pop(ctx);
                    final uri = Uri.parse('https://www.facebook.com/sharer/sharer.php?u=${Uri.encodeComponent(url)}');
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }),
                  _shareChannelBtn(Icons.send, 'Telegram', const Color(0xFF0088CC), () async {
                    final res = await ApiClient.post('/social/posts/${post['id']}/share', {});
                    final url = res['share_url']?.toString() ?? '';
                    if (mounted) setState(() => post['shares_count'] = res['shares_count'] ?? post['shares_count']);
                    if (ctx.mounted) Navigator.pop(ctx);
                    final uri = Uri.parse('https://t.me/share/url?url=${Uri.encodeComponent(url)}&text=${Uri.encodeComponent(postText)}');
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }),
                  _shareChannelBtn(Icons.link, 'Copy Link', const Color(0xFF475569), () async {
                    final res = await ApiClient.post('/social/posts/${post['id']}/share', {});
                    final url = res['share_url']?.toString() ?? '';
                    if (url.isNotEmpty) await Clipboard.setData(ClipboardData(text: url));
                    if (mounted) {
                      setState(() => post['shares_count'] = res['shares_count'] ?? post['shares_count']);
                      AppToast.show(context, type: AppToastType.success, title: 'Link Copied!', message: 'Post link copied to clipboard.');
                    }
                    if (ctx.mounted) Navigator.pop(ctx);
                  }),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _shareChannelBtn(IconData icon, String label, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          children: [
            CircleAvatar(radius: 22, backgroundColor: color.withValues(alpha: 0.14), child: Icon(icon, color: color, size: 22)),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Future<void> _deletePost(int postId) async {
    try {
      await ApiClient.delete('/social/posts/$postId');
      if (mounted) {
        AppToast.show(context, type: AppToastType.success, title: 'Deleted', message: 'Post removed.');
      }
      _load();
    } catch (e) {
      if (mounted) AppToast.show(context, type: AppToastType.error, title: 'Error', message: e.toString());
    }
  }

  Future<void> _reportPostDialog(int postId) async {
    String selectedReason = 'Spam or misleading';
    final detailsCtrl = TextEditingController();
    final reasons = const [
      'Spam or misleading',
      'Harassment or hate speech',
      'Inappropriate or offensive content',
      'False information',
      'Other',
    ];
    bool submitting = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Report Post'),
          content: SizedBox(
            width: 300,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedReason,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Reason', border: OutlineInputBorder(), isDense: true),
                  items: reasons.map((r) => DropdownMenuItem(value: r, child: Text(r, overflow: TextOverflow.ellipsis))).toList(),
                  onChanged: (v) => setDlg(() => selectedReason = v ?? selectedReason),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: detailsCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(hintText: 'Optional details...', border: OutlineInputBorder()),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
              onPressed: submitting
                  ? null
                  : () async {
                      setDlg(() => submitting = true);
                      try {
                        final res = await ApiClient.post('/social/posts/$postId/report', {
                          'reason': selectedReason,
                          'details': detailsCtrl.text.trim(),
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          AppToast.show(context, type: AppToastType.success, title: 'Reported', message: res['message']?.toString() ?? 'Post reported to Admin.');
                        }
                      } catch (e) {
                        if (mounted) AppToast.show(context, type: AppToastType.error, title: 'Error', message: e.toString());
                      } finally {
                        if (ctx.mounted) setDlg(() => submitting = false);
                      }
                    },
              child: const Text('Submit Report'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _blockUser(int userId, String userName) async {
    try {
      await ApiClient.post('/social/block/$userId', {});
      if (mounted) {
        AppToast.show(context, type: AppToastType.warning, title: 'User Blocked', message: '$userName has been blocked.');
      }
      _load();
    } catch (e) {
      if (mounted) AppToast.show(context, type: AppToastType.error, title: 'Error', message: e.toString());
    }
  }

  Future<void> _openCommentsSheet(Map<String, dynamic> post) async {
    final commentCtrl = TextEditingController();
    List<dynamic> comments = [];
    bool loadingComments = true;
    bool sending = false;
    bool fetchedOnce = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          if (!fetchedOnce) {
            fetchedOnce = true;
            ApiClient.get('/social/posts/${post['id']}/comments', cacheTtl: Duration.zero).then((res) {
              if (ctx.mounted) {
                setModalState(() {
                  comments = (res['comments'] as List?) ?? [];
                  loadingComments = false;
                });
              }
            }).catchError((_) {
              if (ctx.mounted) setModalState(() => loadingComments = false);
            });
          }

          Future<void> editOwnComment(Map<String, dynamic> c) async {
            final editCtrl = TextEditingController(text: c['body']?.toString() ?? '');
            await showDialog(
              context: ctx,
              builder: (dCtx) => AlertDialog(
                title: const Text('Edit Your Comment'),
                content: TextField(
                  controller: editCtrl,
                  decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Update comment...'),
                ),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(dCtx), child: const Text('Cancel')),
                  FilledButton(
                    onPressed: () async {
                      final updated = editCtrl.text.trim();
                      if (updated.isEmpty) return;
                      try {
                        await ApiClient.put('/social/comments/${c['id']}', {'body': updated});
                        if (dCtx.mounted) Navigator.pop(dCtx);
                        if (ctx.mounted) setModalState(() => c['body'] = updated);
                      } catch (e) {
                        if (mounted) AppToast.show(context, type: AppToastType.error, title: 'Error', message: e.toString());
                      }
                    },
                    child: const Text('Update'),
                  ),
                ],
              ),
            );
          }

          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 14,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 14,
            ),
            child: SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.68,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Comments (${comments.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                    ],
                  ),
                  const Divider(),
                  Expanded(
                    child: loadingComments
                        ? const Center(child: CircularProgressIndicator())
                        : comments.isEmpty
                            ? const Center(child: Text('No comments yet. Be the first!', style: TextStyle(color: Colors.grey)))
                            : ListView.builder(
                                itemCount: comments.length,
                                itemBuilder: (_, i) {
                                  final c = comments[i] as Map<String, dynamic>;
                                  final author = c['author'] as Map<String, dynamic>?;
                                  final name = author?['name']?.toString() ?? 'User';
                                  final isMine = c['is_owner'] == true;
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        CircleAvatar(
                                          radius: 17,
                                          backgroundColor: const Color(0xFF1877F2).withValues(alpha: 0.15),
                                          child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'U', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1877F2))),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFF1F5F9),
                                                  borderRadius: BorderRadius.circular(14),
                                                ),
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                                    const SizedBox(height: 2),
                                                    Text(c['body']?.toString() ?? '', style: const TextStyle(fontSize: 13, color: Colors.black87)),
                                                  ],
                                                ),
                                              ),
                                              Padding(
                                                padding: const EdgeInsets.only(left: 8, top: 3),
                                                child: Row(
                                                  children: [
                                                    Text(c['created_human']?.toString() ?? '', style: const TextStyle(fontSize: 10, color: Colors.grey)),
                                                    if (isMine) ...[
                                                      const SizedBox(width: 12),
                                                      GestureDetector(
                                                        onTap: () => editOwnComment(c),
                                                        child: const Text('Edit', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF1877F2))),
                                                      ),
                                                      const SizedBox(width: 12),
                                                      GestureDetector(
                                                        onTap: () async {
                                                          try {
                                                            final res = await ApiClient.delete('/social/comments/${c['id']}');
                                                            if (ctx.mounted) setModalState(() => comments.removeAt(i));
                                                            if (mounted) setState(() => post['comments_count'] = res['comments_count'] ?? comments.length);
                                                          } catch (_) {}
                                                        },
                                                        child: const Text('Delete', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.redAccent)),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: commentCtrl,
                          decoration: InputDecoration(
                            hintText: 'Write a comment...',
                            filled: true,
                            fillColor: const Color(0xFFF1F5F9),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      CircleAvatar(
                        backgroundColor: const Color(0xFF1877F2),
                        child: IconButton(
                          icon: sending
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.send, color: Colors.white, size: 18),
                          onPressed: sending
                              ? null
                              : () async {
                                  final body = commentCtrl.text.trim();
                                  if (body.isEmpty) return;
                                  setModalState(() => sending = true);
                                  try {
                                    final res = await ApiClient.post('/social/posts/${post['id']}/comments', {'body': body});
                                    commentCtrl.clear();
                                    if (ctx.mounted) {
                                      setModalState(() {
                                        if (res['comment'] != null) comments.add(res['comment']);
                                      });
                                    }
                                    if (mounted) {
                                      setState(() => post['comments_count'] = res['comments_count'] ?? comments.length);
                                    }
                                  } catch (e) {
                                    if (mounted) AppToast.show(context, type: AppToastType.error, title: 'Error', message: e.toString());
                                  } finally {
                                    if (ctx.mounted) setModalState(() => sending = false);
                                  }
                                },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final myName = user?['name']?.toString() ?? 'Member';
    final myAvatar = user?['avatar_url']?.toString() ?? '';

    final body = RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        children: [
          // Facebook-Style Create Post Card (Admin Toggle Controlled)
          if (_postsEnabled)
            Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: Colors.grey.shade200)),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (myAvatar.isNotEmpty)
                          ClipOval(child: RemoteImage(myAvatar, width: 40, height: 40, fit: BoxFit.cover))
                        else
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: const Color(0xFF1877F2),
                            child: Text(myName.isNotEmpty ? myName[0].toUpperCase() : 'U', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                          ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _contentCtrl,
                            maxLines: 3,
                            minLines: 1,
                            decoration: InputDecoration(
                              hintText: "What's on your mind, $myName?",
                              filled: true,
                              fillColor: const Color(0xFFF1F5F9),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_selectedImage != null) ...[
                      const SizedBox(height: 8),
                      Stack(
                        alignment: Alignment.topRight,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.memory(_selectedImage!.bytes, height: 170, width: double.infinity, fit: BoxFit.cover),
                          ),
                          IconButton(
                            onPressed: () => setState(() => _selectedImage = null),
                            icon: const CircleAvatar(radius: 13, backgroundColor: Colors.black54, child: Icon(Icons.close, size: 15, color: Colors.white)),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    const Divider(height: 1),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (_imagePostsEnabled)
                          TextButton.icon(
                            onPressed: _pickPhoto,
                            icon: const Icon(Icons.photo_library, color: Color(0xFF059669), size: 20),
                            label: const Text('Photo', style: TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.w600)),
                          )
                        else
                          const Padding(
                            padding: EdgeInsets.only(left: 8),
                            child: Text('Unlimited text posts', style: TextStyle(fontSize: 11, color: Colors.grey)),
                          ),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF1877F2),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          ),
                          onPressed: _posting ? null : _publishPost,
                          icon: _posting
                              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.send, size: 15),
                          label: const Text('Post', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            )
          else
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.amber.shade50, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.amber.shade200)),
              child: const Text('New posting is currently paused by Admin.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Color(0xFF78350F))),
            ),

          if (_loading)
            const Padding(padding: EdgeInsets.all(36), child: Center(child: CircularProgressIndicator()))
          else if (_posts.isEmpty)
            const Padding(
              padding: EdgeInsets.all(36),
              child: Center(child: Text('No posts yet. Share the first post!', style: TextStyle(color: Colors.grey))),
            )
          else
            ..._posts.map((raw) {
              final post = raw as Map<String, dynamic>;
              final author = post['author'] as Map<String, dynamic>?;
              final authorName = author?['name']?.toString() ?? 'Member';
              final authorId = (author?['id'] as int?) ?? 0;
              final avatarUrl = author?['avatar_url']?.toString() ?? '';
              final isVerified = author?['kyc_verified'] == true;
              final isOwner = post['is_owner'] == true;
              final isLiked = post['is_liked'] == true;
              final imageUrl = post['image_url']?.toString() ?? '';
              final content = post['content']?.toString() ?? '';
              final sharedPost = post['shared_post'] as Map<String, dynamic>?;

              return Card(
                elevation: 0,
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: Colors.grey.shade200)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListTile(
                      contentPadding: const EdgeInsets.fromLTRB(12, 4, 4, 0),
                      leading: avatarUrl.isNotEmpty
                          ? ClipOval(child: RemoteImage(avatarUrl, width: 42, height: 42, fit: BoxFit.cover))
                          : CircleAvatar(
                              backgroundColor: const Color(0xFF0F172A),
                              child: Text(authorName.isNotEmpty ? authorName[0].toUpperCase() : 'U', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                            ),
                      title: Row(
                        children: [
                          Flexible(child: Text(authorName, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
                          if (isVerified) ...[
                            const SizedBox(width: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE0F2FE),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.verified, color: Color(0xFF1877F2), size: 13),
                                  SizedBox(width: 2),
                                  Text('Verified', style: TextStyle(color: Color(0xFF0369A1), fontSize: 10, fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                          ],
                          if (sharedPost != null) ...[
                            const SizedBox(width: 4),
                            const Text('shared a post', style: TextStyle(fontSize: 12, color: Colors.grey)),
                          ],
                        ],
                      ),
                      subtitle: Row(
                        children: [
                          Text('${post['created_human'] ?? ''} • ', style: const TextStyle(fontSize: 11)),
                          const Icon(Icons.public, size: 12, color: Colors.grey),
                        ],
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (v) {
                          if (v == 'edit') _editPostDialog(post);
                          if (v == 'delete') _deletePost(post['id'] as int);
                          if (v == 'report') _reportPostDialog(post['id'] as int);
                          if (v == 'block' && authorId > 0) _blockUser(authorId, authorName);
                        },
                        itemBuilder: (_) => [
                          if (isOwner) const PopupMenuItem(value: 'edit', child: Text('Edit Post')),
                          if (isOwner) const PopupMenuItem(value: 'delete', child: Text('Delete Post', style: TextStyle(color: Colors.red))),
                          if (!isOwner) const PopupMenuItem(value: 'report', child: Text('Report Post', style: TextStyle(color: Colors.orange))),
                          if (!isOwner && authorId > 0) const PopupMenuItem(value: 'block', child: Text('Block User', style: TextStyle(color: Colors.red))),
                        ],
                      ),
                    ),
                    if (content.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                        child: Text(content, style: const TextStyle(fontSize: 15, height: 1.4)),
                      ),
                    if (sharedPost != null)
                      Container(
                        margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text((sharedPost['author'] as Map?)?['name']?.toString() ?? 'Member', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                  Text(sharedPost['created_human']?.toString() ?? '', style: const TextStyle(fontSize: 10, color: Colors.grey)),
                                  if ((sharedPost['content']?.toString() ?? '').isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Text(sharedPost['content'].toString(), style: const TextStyle(fontSize: 13)),
                                  ],
                                ],
                              ),
                            ),
                            if ((sharedPost['image_url']?.toString() ?? '').isNotEmpty)
                              ClipRRect(
                                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(11)),
                                child: RemoteImage(sharedPost['image_url'].toString(), width: double.infinity, height: 200, fit: BoxFit.cover),
                              ),
                          ],
                        ),
                      ),
                    if (imageUrl.isNotEmpty)
                      RemoteImage(imageUrl, width: double.infinity, height: 280, fit: BoxFit.cover),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (((post['likes_count'] as int?) ?? 0) > 0)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const CircleAvatar(radius: 8, backgroundColor: Color(0xFF1877F2), child: Icon(Icons.thumb_up, size: 10, color: Colors.white)),
                                const SizedBox(width: 2),
                                const CircleAvatar(radius: 8, backgroundColor: Color(0xFFE11D48), child: Icon(Icons.favorite, size: 10, color: Colors.white)),
                                const SizedBox(width: 5),
                                Text('${post['likes_count']}', style: const TextStyle(fontSize: 12, color: Colors.black54)),
                              ],
                            )
                          else
                            const SizedBox.shrink(),
                          Text(
                            '${post['comments_count'] ?? 0} comments • ${post['shares_count'] ?? 0} shares',
                            style: const TextStyle(fontSize: 12, color: Colors.black54),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          TextButton.icon(
                            onPressed: () => _toggleLike(post),
                            icon: Icon(isLiked ? Icons.thumb_up : Icons.thumb_up_outlined, color: isLiked ? const Color(0xFF1877F2) : Colors.grey.shade700, size: 19),
                            label: Text('Like', style: TextStyle(color: isLiked ? const Color(0xFF1877F2) : Colors.grey.shade700, fontSize: 13, fontWeight: FontWeight.w600)),
                          ),
                          TextButton.icon(
                            onPressed: () => _openCommentsSheet(post),
                            icon: Icon(Icons.chat_bubble_outline, color: Colors.grey.shade700, size: 18),
                            label: Text('Comment', style: TextStyle(color: Colors.grey.shade700, fontSize: 13, fontWeight: FontWeight.w600)),
                          ),
                          TextButton.icon(
                            onPressed: () => _openShareSheet(post),
                            icon: Icon(Icons.share_outlined, color: Colors.grey.shade700, size: 18),
                            label: Text('Share', style: TextStyle(color: Colors.grey.shade700, fontSize: 13, fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );

    if (widget.embedded) return body;

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: const Text('Community Feed'),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FriendsScreen())),
            icon: const Icon(Icons.people_alt_outlined, color: Colors.white, size: 18),
            label: const Text('Friends & Chat', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: body,
    );
  }
}
