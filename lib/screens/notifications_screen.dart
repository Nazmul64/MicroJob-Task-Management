import 'package:flutter/material.dart';
import '../core/api_client.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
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
      final res = await ApiClient.get('/notifications');
      setState(() => _items = (res['notifications'] as List?) ?? []);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markRead(int id) async {
    await ApiClient.post('/notifications/$id/read', {});
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? const Center(child: Text('No notifications yet.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _items.length,
                  itemBuilder: (_, i) {
                    final n = _items[i] as Map<String, dynamic>;
                    final read = n['is_read'] == true;
                    return Card(
                      color: read ? null : Colors.indigo.shade50,
                      child: ListTile(
                        title: Text(n['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(n['message'] ?? ''),
                        trailing: read
                            ? const Icon(Icons.done_all, size: 18, color: Colors.grey)
                            : TextButton(onPressed: () => _markRead(n['id'] as int), child: const Text('Read')),
                      ),
                    );
                  },
                ),
    );
  }
}
