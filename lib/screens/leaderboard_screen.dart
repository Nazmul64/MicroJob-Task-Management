import 'package:flutter/material.dart';
import '../core/api_client.dart';
import '../widgets/remote_image.dart';

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  Map<String, dynamic> _data = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ApiClient.get('/leaderboard');
      setState(() => _data = res);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _buildList(List<dynamic> items, {required String amountKey, required Color amountColor}) {
    if (items.isEmpty) {
      return const Center(child: Text('No rankings yet.', style: TextStyle(color: Colors.grey)));
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(14),
        itemCount: items.length,
        itemBuilder: (_, i) {
          final row = items[i] as Map<String, dynamic>;
          final rank = (row['rank'] as int?) ?? (i + 1);
          final name = row['name']?.toString() ?? 'Member';
          final avatarUrl = row['avatar_url'] as String?;
          final amount = ((row[amountKey] as num?) ?? 0).toDouble();
          final badge = rank == 1 ? '🥇' : (rank == 2 ? '🥈' : (rank == 3 ? '🥉' : '#$rank'));

          return Card(
            child: ListTile(
              leading: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(width: 28, child: Text(badge, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15))),
                  if (avatarUrl != null && avatarUrl.isNotEmpty)
                    ClipOval(
                      child: RemoteImage(
                        avatarUrl,
                        width: 36,
                        height: 36,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => CircleAvatar(radius: 18, child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'U')),
                      ),
                    )
                  else
                    CircleAvatar(
                      radius: 18,
                      child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'U'),
                    ),
                ],
              ),
              title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
              trailing: Text(
                '৳${amount.toStringAsFixed(2)}',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: amountColor),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Leaderboard (Top 10)'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Freelancers'),
              Tab(text: 'Clients'),
              Tab(text: 'Referrers'),
            ],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  _buildList((_data['top_freelancers'] as List?) ?? [], amountKey: 'earned', amountColor: Colors.green.shade700),
                  _buildList((_data['top_clients'] as List?) ?? [], amountKey: 'spent', amountColor: Colors.blue.shade700),
                  _buildList((_data['top_referrers'] as List?) ?? [], amountKey: 'earned', amountColor: Colors.purple.shade700),
                ],
              ),
      ),
    );
  }
}
