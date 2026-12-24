import 'package:flutter/material.dart';
import '../core/api_client.dart';
import '../core/app_toast.dart';
import '../widgets/remote_image.dart';
import 'user_chat_screen.dart';

class FriendsScreen extends StatefulWidget {
  final bool embedded;
  const FriendsScreen({super.key, this.embedded = false});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  List<dynamic> _friends = [];
  List<dynamic> _incoming = [];
  List<dynamic> _outgoing = [];
  List<dynamic> _discover = [];
  List<dynamic> _blocked = [];
  final _searchCtrl = TextEditingController();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final q = _searchCtrl.text.trim();
      final res = await ApiClient.get('/social/friends${q.isNotEmpty ? '?q=${Uri.encodeComponent(q)}' : ''}', cacheTtl: Duration.zero);
      if (mounted) {
        setState(() {
          _friends = (res['friends'] as List?) ?? [];
          _incoming = (res['incoming_requests'] as List?) ?? [];
          _outgoing = (res['outgoing_requests'] as List?) ?? [];
          _discover = (res['discover_users'] as List?) ?? [];
          _blocked = (res['blocked_users'] as List?) ?? [];
        });
      }
    } catch (e) {
      if (mounted) AppToast.show(context, type: AppToastType.error, title: 'Error', message: e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _action(Future<Map<String, dynamic>> Function() fn) async {
    try {
      final res = await fn();
      if (mounted) {
        AppToast.show(context, type: AppToastType.success, title: 'Done', message: res['message']?.toString() ?? 'Updated!');
      }
      _load();
    } catch (e) {
      if (mounted) AppToast.show(context, type: AppToastType.error, title: 'Error', message: e.toString());
    }
  }

  Widget _avatar(Map<String, dynamic> u) {
    final url = u['avatar_url']?.toString() ?? '';
    final name = u['name']?.toString() ?? 'U';
    if (url.isNotEmpty) {
      return ClipOval(child: RemoteImage(url, width: 42, height: 42, fit: BoxFit.cover));
    }
    return CircleAvatar(
      backgroundColor: const Color(0xFF0F172A),
      child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'U', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabBar = TabBar(
      controller: _tabCtrl,
      isScrollable: true,
      labelColor: widget.embedded ? const Color(0xFF0F172A) : Colors.white,
      unselectedLabelColor: widget.embedded ? Colors.grey : Colors.white70,
      indicatorColor: widget.embedded ? const Color(0xFF059669) : Colors.amberAccent,
      tabs: [
        Tab(text: 'Friends (${_friends.length})'),
        Tab(text: 'Requests (${_incoming.length})'),
        const Tab(text: 'Find People'),
        Tab(text: 'Blocked (${_blocked.length})'),
      ],
    );

    final content = _loading
        ? const Center(child: CircularProgressIndicator())
        : TabBarView(
            controller: _tabCtrl,
            children: [
                // 1. Friends (Live Chat)
                RefreshIndicator(
                  onRefresh: _load,
                  child: _friends.isEmpty
                      ? ListView(children: const [Padding(padding: EdgeInsets.all(36), child: Center(child: Text('No friends yet. Go to "Find People" to add friends and start live chat!')))])
                      : ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: _friends.length,
                          itemBuilder: (_, i) {
                            final f = _friends[i] as Map<String, dynamic>;
                            final unread = (f['unread_count'] as int?) ?? 0;
                            return Card(
                              child: ListTile(
                                leading: _avatar(f),
                                title: Text(f['name']?.toString() ?? 'Member', style: const TextStyle(fontWeight: FontWeight.bold)),
                                subtitle: Text(f['last_message']?.toString() ?? (f['country']?.toString() ?? 'Tap Chat to message live'), maxLines: 1, overflow: TextOverflow.ellipsis),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    FilledButton.tonalIcon(
                                      onPressed: () async {
                                        await Navigator.push(
                                          context,
                                          MaterialPageRoute(builder: (_) => UserChatScreen(friend: f)),
                                        );
                                        _load();
                                      },
                                      icon: const Icon(Icons.chat, size: 16),
                                      label: Text(unread > 0 ? 'Chat ($unread)' : 'Chat'),
                                    ),
                                    PopupMenuButton<String>(
                                      onSelected: (v) {
                                        if (v == 'unfriend') _action(() => ApiClient.delete('/social/friends/${f['id']}'));
                                        if (v == 'block') _action(() => ApiClient.post('/social/block/${f['id']}', {}));
                                      },
                                      itemBuilder: (_) => const [
                                        PopupMenuItem(value: 'unfriend', child: Text('Unfriend')),
                                        PopupMenuItem(value: 'block', child: Text('Block User', style: TextStyle(color: Colors.red))),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),

                // 2. Requests (Incoming & Outgoing)
                RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      const Text('Incoming Friend Requests', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      const SizedBox(height: 8),
                      if (_incoming.isEmpty)
                        const Padding(padding: EdgeInsets.all(16), child: Text('No incoming friend requests.', style: TextStyle(color: Colors.grey))),
                      ..._incoming.map((raw) {
                        final req = raw as Map<String, dynamic>;
                        final u = (req['user'] as Map<String, dynamic>?) ?? {};
                        return Card(
                          child: ListTile(
                            leading: _avatar(u),
                            title: Text(u['name']?.toString() ?? 'Member', style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text(req['created_human']?.toString() ?? ''),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                FilledButton(
                                  onPressed: () => _action(() => ApiClient.post('/social/friends/accept/${req['friendship_id']}', {})),
                                  child: const Text('Accept'),
                                ),
                                const SizedBox(width: 6),
                                OutlinedButton(
                                  onPressed: () => _action(() => ApiClient.post('/social/friends/reject/${req['friendship_id']}', {})),
                                  child: const Text('Decline'),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                      const SizedBox(height: 16),
                      const Text('Sent Requests', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      const SizedBox(height: 8),
                      if (_outgoing.isEmpty)
                        const Padding(padding: EdgeInsets.all(16), child: Text('No pending sent requests.', style: TextStyle(color: Colors.grey))),
                      ..._outgoing.map((raw) {
                        final req = raw as Map<String, dynamic>;
                        final u = (req['user'] as Map<String, dynamic>?) ?? {};
                        return Card(
                          child: ListTile(
                            leading: _avatar(u),
                            title: Text(u['name']?.toString() ?? 'Member'),
                            trailing: TextButton(
                              onPressed: () => _action(() => ApiClient.post('/social/friends/reject/${req['friendship_id']}', {})),
                              child: const Text('Cancel', style: TextStyle(color: Colors.red)),
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),

                // 3. Find People
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _searchCtrl,
                              decoration: const InputDecoration(
                                hintText: 'Search members by name...',
                                prefixIcon: Icon(Icons.search),
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              onSubmitted: (_) => _load(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(onPressed: _load, child: const Text('Search')),
                        ],
                      ),
                    ),
                    Expanded(
                      child: _discover.isEmpty
                          ? const Center(child: Text('No users found.', style: TextStyle(color: Colors.grey)))
                          : ListView.builder(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              itemCount: _discover.length,
                              itemBuilder: (_, i) {
                                final u = _discover[i] as Map<String, dynamic>;
                                return Card(
                                  child: ListTile(
                                    leading: _avatar(u),
                                    title: Text(u['name']?.toString() ?? 'Member', style: const TextStyle(fontWeight: FontWeight.bold)),
                                    subtitle: Text(u['country']?.toString() ?? 'Bangladesh', style: const TextStyle(fontSize: 12)),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        FilledButton.tonal(
                                          onPressed: () => _action(() => ApiClient.post('/social/friends/request/${u['id']}', {})),
                                          child: const Text('+ Add'),
                                        ),
                                        const SizedBox(width: 4),
                                        IconButton(
                                          tooltip: 'Block User',
                                          icon: const Icon(Icons.block, color: Colors.redAccent, size: 20),
                                          onPressed: () => _action(() => ApiClient.post('/social/block/${u['id']}', {})),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),

                // 4. Blocked Users
                RefreshIndicator(
                  onRefresh: _load,
                  child: _blocked.isEmpty
                      ? ListView(children: const [Padding(padding: EdgeInsets.all(36), child: Center(child: Text('No blocked users.', style: TextStyle(color: Colors.grey))))])
                      : ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: _blocked.length,
                          itemBuilder: (_, i) {
                            final u = _blocked[i] as Map<String, dynamic>;
                            return Card(
                              child: ListTile(
                                leading: _avatar(u),
                                title: Text(u['name']?.toString() ?? 'User'),
                                trailing: OutlinedButton(
                                  onPressed: () => _action(() => ApiClient.delete('/social/block/${u['id']}')),
                                  child: const Text('Unblock'),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            );

    if (widget.embedded) {
      return Column(
        children: [
          Material(color: Colors.white, elevation: 0.5, child: tabBar),
          Expanded(child: content),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Friends & Live Chat'),
        bottom: tabBar,
      ),
      body: content,
    );
  }
}
