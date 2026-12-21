import 'dart:async';
import 'package:flutter/material.dart';
import '../core/api_client.dart';
import '../widgets/remote_image.dart';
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
      if (!mounted) return;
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
      if (mounted) setState(() => _error = e.toString());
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

  String _timeLeftLabel(String? iso) {
    if (iso == null || iso.isEmpty) return 'Open';
    try {
      final dt = DateTime.parse(iso);
      final diff = dt.difference(DateTime.now()).inDays;
      return '${diff < 1 ? 1 : diff} days';
    } catch (_) {
      return 'Open';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return Center(child: Text(_error!, style: const TextStyle(color: Colors.red)));

    final hasSub = _slots['has_active_subscription'] == true;
    final parsedFree = int.tryParse(_slots['free_trial_remaining']?.toString() ?? '');
    final freeRemaining = parsedFree ?? (hasSub ? 0 : (_tasks.isNotEmpty ? _tasks.length.clamp(1, 3) : 0));
    final activeFilters = (_selectedCategoryId != null ? 1 : 0) + (_selectedLocation != 'anywhere' ? 1 : 0);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Header + 3 KPI Pills (Exact Website Style)
          const Text(
            'OPPORTUNITIES',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF94A3B8), letterSpacing: 1.0),
          ),
          const SizedBox(height: 2),
          const Text(
            'Available jobs',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFF0F172A)),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _kpiPill('💼', 'JOBS', '${_tasks.length}', const Color(0xFF059669))),
              const SizedBox(width: 8),
              Expanded(
                child: _kpiPill(
                  '⚡',
                  hasSub ? 'SLOTS LEFT' : 'FREE LEFT',
                  hasSub ? '${_slots['remaining_today']}/${_slots['daily_limit']}' : '$freeRemaining/3',
                  const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: _kpiPill('🎛️', 'FILTERS', activeFilters > 0 ? '$activeFilters Active' : 'None', const Color(0xFF4F46E5))),
            ],
          ),
          const SizedBox(height: 10),

          // Free Trial Info Banner
          if (!hasSub)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: freeRemaining > 0 ? const Color(0xFFEEF2FF) : const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: freeRemaining > 0 ? const Color(0xFFC7D2FE) : const Color(0xFFFDE68A)),
              ),
              child: Text(
                freeRemaining > 0
                    ? 'Free Trial Mode: You have $freeRemaining of 3 free tasks left. Buy a package to unlock withdrawals.'
                    : 'Free trial used (3/3). Purchase a subscription package to continue working.',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: freeRemaining > 0 ? const Color(0xFF312E81) : const Color(0xFF78350F),
                ),
              ),
            ),
          const SizedBox(height: 10),

          // Category & Location Filter Card (Exact Website Style)
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    initialValue: _selectedCategoryId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.filter_alt_outlined, size: 17),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                    ),
                    items: [
                      const DropdownMenuItem<int?>(value: null, child: Text('All Categories', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13))),
                      ..._categories.map((raw) {
                        final c = raw as Map<String, dynamic>;
                        return DropdownMenuItem<int?>(
                          value: c['id'] as int,
                          child: Text(c['name'].toString(), overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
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
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: _pickLocationModal,
                    icon: const Icon(Icons.location_on_outlined, size: 17, color: Color(0xFFE11D48)),
                    label: Text(
                      _selectedLocation == 'anywhere' ? 'Anywhere' : _selectedLocation,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          const Padding(
            padding: EdgeInsets.only(left: 2, bottom: 6),
            child: Text('Latest Jobs', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF64748B))),
          ),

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
                  const Text('DAILY TASK QUOTA COMPLETED', style: TextStyle(color: Colors.indigoAccent, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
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
            const Card(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: Text('No available jobs match your filter right now.', style: TextStyle(color: Color(0xFF64748B)))),
              ),
            )
          else
            ..._tasks.asMap().entries.map((entry) {
              final idx = entry.key;
              final t = entry.value as Map<String, dynamic>;
              final isFeatured = idx < 3;
              final limit = (t['worker_limit'] as int?) ?? 100;
              final done = (t['completed_count'] as int?) ?? 0;
              final left = (t['slots_left'] as int?) ?? (limit - done).clamp(0, limit);
              final pct = limit > 0 ? (done / limit).clamp(0.0, 1.0) : 0.0;
              final subCat = t['subcategory_name'] as String?;
              final posterName = t['poster_name']?.toString() ?? 'Admin';
              final posterAvatar = t['poster_avatar_url'] as String?;
              final roleLabel = t['posted_by_role'] == 'client' ? 'Client' : 'Verified';
              final locLabel = t['location_type'] == 'specific' ? 'Specific Countries' : 'International';

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: isFeatured ? const Color(0xFFECFDF5) : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: isFeatured ? const Color(0xFFA7F3D0) : const Color(0xFFE2E8F0)),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TaskDetailScreen(task: t, isFreeTrial: !hasSub),
                      ),
                    );
                    _load();
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (isFeatured)
                              Container(
                                width: 24,
                                height: 24,
                                margin: const EdgeInsets.only(right: 8, top: 1),
                                decoration: BoxDecoration(color: const Color(0xFF059669), borderRadius: BorderRadius.circular(6)),
                                alignment: Alignment.center,
                                child: const Text('⚡', style: TextStyle(fontSize: 12)),
                              ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t['title'] ?? '',
                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: Color(0xFF0F172A)),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '📁 ${t['category'] ?? 'General'}${subCat != null && subCat.isNotEmpty ? ' / $subCat' : ''}',
                                    style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                const Text('PAYMENT', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Color(0xFF94A3B8))),
                                Text(
                                  '৳${((t['reward_amount'] as num?) ?? 0).toStringAsFixed(2)}',
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Color(0xFF059669)),
                                ),
                                const Text('per task', style: TextStyle(fontSize: 9, color: Color(0xFF94A3B8))),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            if (posterAvatar != null && posterAvatar.isNotEmpty)
                              ClipOval(
                                child: RemoteImage(
                                  posterAvatar,
                                  width: 24,
                                  height: 24,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => CircleAvatar(
                                    radius: 12,
                                    backgroundColor: const Color(0xFFE0E7FF),
                                    child: Text(posterName[0].toUpperCase(), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF3730A3))),
                                  ),
                                ),
                              )
                            else
                              CircleAvatar(
                                radius: 12,
                                backgroundColor: const Color(0xFFE0E7FF),
                                child: Text(posterName[0].toUpperCase(), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF3730A3))),
                              ),
                            const SizedBox(width: 6),
                            Text(posterName, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
                            const SizedBox(width: 4),
                            Text('★ $roleLabel', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFFD97706))),
                            const Spacer(),
                            Text('Time Left: ${_timeLeftLabel(t['expiration_date'] as String?)}', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Text('📍 $locLabel', style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
                            const Spacer(),
                            Text('$left left', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF334155))),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Text('$done/$limit', style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8), fontFamily: 'monospace')),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(99),
                                child: LinearProgressIndicator(
                                  value: pct,
                                  minHeight: 5,
                                  color: const Color(0xFF10B981),
                                  backgroundColor: const Color(0xFFE2E8F0),
                                ),
                              ),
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

  Widget _kpiPill(String emoji, String label, String value, Color valColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$emoji $label', style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Color(0xFF94A3B8)), maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: valColor), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
