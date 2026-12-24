import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../core/api_client.dart';
import '../core/app_toast.dart';
import '../widgets/remote_image.dart';
import 'friends_screen.dart';

class SocialFeedScreen extends StatefulWidget {
  const SocialFeedScreen({super.key});

  @override
  State<SocialFeedScreen> createState() => _SocialFeedScreenState();
}

class _SocialFeedScreenState extends State<SocialFeedScreen> {
  List<dynamic> _posts = [];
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
        setState(() => _posts = (res['posts'] as List?) ?? []);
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
        files: _selectedImage != null ? [_selectedImage!] : null,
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

  Future<void> _toggleLike(Map<String, dynamic> post) async {
    try {
      final res = await ApiClient.post('/social/posts/${post['id']}/like', {});
      setState(() {
        post['is_liked'] = res['is_liked'] == true;
        post['likes_count'] = res['likes_count'] ?? post['likes_count'];
      });
    } catch (_) {}
  }

  Future<void> _sharePost(Map<String, dynamic> post) async {
    try {
      final res = await ApiClient.post('/social/posts/${post['id']}/share', {});
      final url = res['share_url']?.toString() ?? '';
      if (url.isNotEmpty) {
        await Clipboard.setData(ClipboardData(text: url));
      }
      setState(() {
        post['shares_count'] = res['shares_count'] ?? ((post['shares_count'] as int?) ?? 0) + 1;
      });
      if (mounted) {
        AppToast.show(context, type: AppToastType.success, title: 'Shared!', message: 'Post link copied to clipboard.');
      }
    } catch (_) {}
  }

  Future<void> _deletePost(int postId) async {
    try {
      await ApiClient.delete('/social/posts/$postId');
      if (mounted) {
        AppToast.show(context, type: AppToastType.success, title: 'Deleted', message: 'Post removed.');
      }
      _load();
    } catch (e) {
      if (mounted) {
        AppToast.show(context, type: AppToastType.error, title: 'Error', message: e.toString());
      }
    }
  }

  Future<void> _blockUser(int userId, String userName) async {
    try {
      await ApiClient.post('/social/block/$userId', {});
      if (mounted) {
        AppToast.show(context, type: AppToastType.warning, title: 'User Blocked', message: '$userName has been blocked.');
      }
      _load();
    } catch (e) {
      if (mounted) {
        AppToast.show(context, type: AppToastType.error, title: 'Error', message: e.toString());
      }
    }
  }

  Future<void> _openCommentsSheet(Map<String, dynamic> post) async {
    final commentCtrl = TextEditingController();
    List<dynamic> comments = [];
    bool loadingComments = true;
    bool sending = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          if (loadingComments) {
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

          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
            ),
            child: SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.65,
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
                                  return ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    leading: CircleAvatar(
                                      radius: 16,
                                      backgroundColor: Colors.indigo.shade100,
                                      child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'U', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                    ),
                                    title: Row(
                                      children: [
                                        Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                        const SizedBox(width: 6),
                                        Text(c['created_human']?.toString() ?? '', style: const TextStyle(fontSize: 10, color: Colors.grey)),
                                      ],
                                    ),
                                    subtitle: Text(c['body']?.toString() ?? '', style: const TextStyle(fontSize: 13, color: Colors.black87)),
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
                          decoration: const InputDecoration(
                            hintText: 'Write a comment...',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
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
                                  if (mounted) {
                                    AppToast.show(context, type: AppToastType.error, title: 'Error', message: e.toString());
                                  }
                                } finally {
                                  if (ctx.mounted) setModalState(() => sending = false);
                                }
                              },
                        child: const Text('Send'),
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
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            // Create Post Composer
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: Colors.grey.shade200)),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _contentCtrl,
                      maxLines: 3,
                      minLines: 2,
                      decoration: const InputDecoration(
                        hintText: "What's on your mind? Share an update...",
                        border: InputBorder.none,
                      ),
                    ),
                    if (_selectedImage != null) ...[
                      const SizedBox(height: 6),
                      Stack(
                        alignment: Alignment.topRight,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.memory(_selectedImage!.bytes, height: 150, width: double.infinity, fit: BoxFit.cover),
                          ),
                          IconButton(
                            onPressed: () => setState(() => _selectedImage = null),
                            icon: const CircleAvatar(radius: 13, backgroundColor: Colors.black54, child: Icon(Icons.close, size: 15, color: Colors.white)),
                          ),
                        ],
                      ),
                    ],
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton.icon(
                          onPressed: _pickPhoto,
                          icon: const Icon(Icons.photo_library_outlined, color: Color(0xFF059669)),
                          label: const Text('Add Photo'),
                        ),
                        FilledButton.icon(
                          onPressed: _posting ? null : _publishPost,
                          icon: _posting
                              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.send, size: 16),
                          label: const Text('Post'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),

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

                return Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: Colors.grey.shade200)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListTile(
                        leading: avatarUrl.isNotEmpty
                            ? ClipOval(child: RemoteImage(avatarUrl, width: 40, height: 40, fit: BoxFit.cover))
                            : CircleAvatar(
                                backgroundColor: const Color(0xFF0F172A),
                                child: Text(authorName.isNotEmpty ? authorName[0].toUpperCase() : 'U', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                              ),
                        title: Row(
                          children: [
                            Flexible(child: Text(authorName, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
                            if (isVerified) ...[
                              const SizedBox(width: 4),
                              const Icon(Icons.verified, color: Colors.lightBlue, size: 15),
                            ],
                          ],
                        ),
                        subtitle: Text(post['created_human']?.toString() ?? '', style: const TextStyle(fontSize: 11)),
                        trailing: PopupMenuButton<String>(
                          onSelected: (v) {
                            if (v == 'delete') _deletePost(post['id'] as int);
                            if (v == 'block' && authorId > 0) _blockUser(authorId, authorName);
                          },
                          itemBuilder: (_) => [
                            if (isOwner) const PopupMenuItem(value: 'delete', child: Text('Delete Post', style: TextStyle(color: Colors.red))),
                            if (!isOwner && authorId > 0) const PopupMenuItem(value: 'block', child: Text('Block User', style: TextStyle(color: Colors.red))),
                          ],
                        ),
                      ),
                      if (content.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                          child: Text(content, style: const TextStyle(fontSize: 14, height: 1.4)),
                        ),
                      if (imageUrl.isNotEmpty)
                        RemoteImage(imageUrl, width: double.infinity, height: 260, fit: BoxFit.cover),
                      const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            TextButton.icon(
                              onPressed: () => _toggleLike(post),
                              icon: Icon(isLiked ? Icons.favorite : Icons.favorite_border, color: isLiked ? Colors.red : Colors.grey.shade700, size: 19),
                              label: Text('Like (${post['likes_count'] ?? 0})', style: TextStyle(color: isLiked ? Colors.red : Colors.grey.shade700, fontSize: 12)),
                            ),
                            TextButton.icon(
                              onPressed: () => _openCommentsSheet(post),
                              icon: Icon(Icons.chat_bubble_outline, color: Colors.grey.shade700, size: 18),
                              label: Text('Comment (${post['comments_count'] ?? 0})', style: TextStyle(color: Colors.grey.shade700, fontSize: 12)),
                            ),
                            TextButton.icon(
                              onPressed: () => _sharePost(post),
                              icon: Icon(Icons.share_outlined, color: Colors.grey.shade700, size: 18),
                              label: Text('Share (${post['shares_count'] ?? 0})', style: TextStyle(color: Colors.grey.shade700, fontSize: 12)),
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
      ),
    );
  }
}
