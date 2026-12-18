import 'dart:async';
import 'package:flutter/material.dart';
import '../core/api_client.dart';
import 'task_detail_screen.dart';

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  List<dynamic> _tasks = [];
  List<dynamic> _categories = [];
  Map<String, dynamic> _countryZones = {};
  Map<String, dynamic> _slots = {};
  int? _selectedCategoryId;
  String _selectedLocation = 'anywhere';
  bool _loading = true;
  String? _error;
  Timer? _cooldownTimer;
  int _unlockRemainingSeconds = 0;

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    super.dispose();
  }

  void _startCooldownCountdown(int seconds) {
    _cooldownTimer?.cancel();
    _unlockRemainingSeconds = seconds;
    if (seconds <= 0) return;
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_unlockRemainingSeconds <= 1) {
        timer.cancel();
        setState(() => _unlockRemainingSeconds = 0);
        _load();
      } else {
        setState(() => _unlockRemainingSeconds--);
      }
    });
  }

  String _formatCountdown(int secs) {
    final h = (secs ~/ 3600).toString().padLeft(2, '0');
    final m = ((secs % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (secs % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  Future<void> _loadInitial() async {
    try {
      final meta = await ApiClient.get('/client/job-meta');
      _categories = (meta['categories'] as List?) ?? [];
      _countryZones = (meta['country_zones'] as Map<String, dynamic>?) ?? {};
    } catch (_) {}
    await _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final params = <String>[];
      if (_selectedCategoryId != null) params.add('category_id=$_selectedCategoryId');
      if (_selectedLocation != 'anywhere') params.add('location=${Uri.encodeComponent(_selectedLocation)}');
      final query = params.isEmpty ? '' : '?${params.join('&')}';
      final res = await ApiClient.get('/tasks$query');
      final slots = (res['slot_summary'] as Map<String, dynamic>?) ?? {};
      setState(() {
        _tasks = (res['tasks'] as List?) ?? [];
        _slots = slots;
      });
      if (slots['is_cooldown_locked'] == true) {
        _startCooldownCountdown(((slots['unlock_in_seconds'] as num?) ?? 0).toInt());
      } else {
        _cooldownTimer?.cancel();
        _unlockRemainingSeconds = 0;
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickLocationModal() async {
    String search = '';
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final q = search.toLowerCase().trim();
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.75,
            builder: (_, scrollCtrl) => Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const Text('Filter by Location', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Search countries...',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (v) => setModalState(() => search = v),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView(
                      controller: scrollCtrl,
                      children: [
                        ListTile(
                          dense: true,
                          title: const Text('Anywhere'),
                          trailing: _selectedLocation == 'anywhere' ? const Icon(Icons.check, color: Colors.green) : null,
                          onTap: () {
                            Navigator.pop(ctx);
                            setState(() => _selectedLocation = 'anywhere');
                            _load();
                          },
                        ),
                        ListTile(
                          dense: true,
                          title: const Text('🌐 International'),
                          trailing: _selectedLocation == 'international' ? const Icon(Icons.check, color: Colors.green) : null,
                          onTap: () {
                            Navigator.pop(ctx);
                            setState(() => _selectedLocation = 'international');
                            _load();
                          },
                        ),
                        ..._countryZones.entries.expand((entry) {
                          final countries = (entry.value as List)
                              .map((e) => e.toString())
                              .where((c) => q.isEmpty || c.toLowerCase().contains(q) || entry.key.toLowerCase().contains(q))
                              .toList();
                          if (countries.isEmpty) return <Widget>[];
                          return <Widget>[
                            Padding(
                              padding: const EdgeInsets.only(top: 10, left: 12, bottom: 4),
                              child: Text('${entry.key} (${countries.length})', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
                            ),
                            ...countries.map((c) => ListTile(
                                  dense: true,
                                  title: Text(c),
                                  trailing: _selectedLocation == c ? const Icon(Icons.check, color: Colors.green) : null,
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    setState(() => _selectedLocation = c);
                                    _load();
                                  },
                                )),
                          ];
                        }),
                      ],
                    ),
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
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return Center(child: Text(_error!, style: const TextStyle(color: Colors.red)));

    final hasSub = _slots['has_active_subscription'] == true;
    final freeRemaining = (_slots['free_trial_remaining'] as int?) ?? 0;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Slot / Free Trial Banner
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: hasSub ? Colors.indigo.shade50 : (freeRemaining > 0 ? Colors.blue.shade50 : Colors.amber.shade50),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              hasSub
                  ? "Today's Remaining Task Slots: ${_slots['remaining_today']} / ${_slots['daily_limit']} • Available Jobs: ${_tasks.length}"
                  : (freeRemaining > 0
                      ? 'Free Trial: $freeRemaining of 3 free tasks left (buy a package to unlock withdrawals)'
                      : 'Free trial used (3/3). Activate a subscription package to continue working.'),
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: hasSub ? Colors.indigo.shade900 : Colors.blue.shade900,
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Category + Location Filter Bar
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int?>(
                  initialValue: _selectedCategoryId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    border: OutlineInputBorder(),
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  ),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('All Categories', overflow: TextOverflow.ellipsis)),
                    ..._categories.map((raw) {
                      final c = raw as Map<String, dynamic>;
                      return DropdownMenuItem<int?>(
                        value: c['id'] as int,
                        child: Text(c['name'].toString(), overflow: TextOverflow.ellipsis),
                      );
                    }),
                  ],
                  onChanged: (v) {
                    setState(() => _selectedCategoryId = v);
                    _load();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 10)),
                  onPressed: _pickLocationModal,
                  icon: const Icon(Icons.location_on_outlined, size: 18),
                  label: Text(
                    _selectedLocation == 'anywhere' ? 'Anywhere' : _selectedLocation,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (_slots['is_cooldown_locked'] == true)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.indigo.shade900, Colors.blueGrey.shade900],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  const Icon(Icons.lock_clock, size: 48, color: Colors.amberAccent),
                  const SizedBox(height: 12),
                  const Text(
                    'DAILY TASK QUOTA COMPLETED',
                    style: TextStyle(color: Colors.indigoAccent, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'All ${_slots['daily_limit']}/${_slots['daily_limit']} tasks completed for this cycle!',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Next batch unlocks automatically after ${_slots['reset_hours'] ?? 12} hours.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white12,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Column(
                      children: [
                        const Text('NEXT TASKS UNLOCK IN', style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        Text(
                          _formatCountdown(_unlockRemainingSeconds),
                          style: const TextStyle(color: Colors.greenAccent, fontSize: 28, fontWeight: FontWeight.bold, fontFamily: 'monospace'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else if (!hasSub && freeRemaining <= 0)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.amber.shade200),
              ),
              child: Column(
                children: [
                  Icon(Icons.workspace_premium, size: 44, color: Colors.amber.shade800),
                  const SizedBox(height: 10),
                  const Text('Subscription Package Required', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  const Text(
                    'Your 3 free trial tasks are used. Buy a subscription package from the Packages tab to unlock your daily tasks and withdrawals.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: Colors.black87),
                  ),
                ],
              ),
            )
          else if (_tasks.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: Text('No available jobs match your filter right now.')),
            ),
          ..._tasks.map((raw) {
            final t = raw as Map<String, dynamic>;
            final submittedToday = t['submitted_today'] == true;
            final limit = (t['worker_limit'] as int?) ?? 100;
            final done = (t['completed_count'] as int?) ?? 0;
            final left = (t['slots_left'] as int?) ?? (limit - done).clamp(0, limit);
            final pct = limit > 0 ? (done / limit).clamp(0.0, 1.0) : 0.0;
            final subCat = t['subcategory_name'] as String?;

            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: submittedToday
                    ? null
                    : () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => TaskDetailScreen(task: t)),
                        );
                        _load();
                      },
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              t['title'] ?? '',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.green.shade200),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  'Payment',
                                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: Colors.green.shade800),
                                ),
                                Text(
                                  '৳${((t['reward_amount'] as num?) ?? 0).toStringAsFixed(2)}',
                                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.green.shade700),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${t['category'] ?? 'Task'}${subCat != null && subCat.isNotEmpty ? ' / $subCat' : ''} • ${t['location_type'] == 'specific' ? 'Specific Countries' : 'International'}',
                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text('$done/$limit', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: LinearProgressIndicator(
                              value: pct,
                              minHeight: 6,
                              borderRadius: BorderRadius.circular(4),
                              color: Colors.green,
                              backgroundColor: Colors.grey.shade200,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            submittedToday ? 'Done ✓' : '$left left',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: submittedToday ? Colors.green : Colors.indigo),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
