import 'package:flutter/material.dart';
import '../core/api_client.dart';

class ClientJobsScreen extends StatefulWidget {
  const ClientJobsScreen({super.key});

  @override
  State<ClientJobsScreen> createState() => _ClientJobsScreenState();
}

class _ClientJobsScreenState extends State<ClientJobsScreen> {
  Map<String, dynamic> _dash = {};
  List<dynamic> _jobs = [];
  List<dynamic> _categories = [];
  Map<String, dynamic> _countryZones = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await Future.wait([
        ApiClient.get('/client/dashboard'),
        ApiClient.get('/client/jobs'),
        ApiClient.get('/client/job-meta'),
      ]);
      setState(() {
        _dash = res[0];
        _jobs = (res[1]['jobs'] as List?) ?? [];
        _categories = (res[2]['categories'] as List?) ?? [];
        _countryZones = (res[2]['country_zones'] as Map<String, dynamic>?) ?? {};
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openPostJobModal() async {
    if (_categories.isEmpty) return;
    int catId = (_categories.first as Map)['id'] as int;
    String? subName;
    String locationType = 'international';
    final Set<String> selectedCountries = {'Bangladesh'};
    final titleCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final instCtrl = TextEditingController();
    final workersCtrl = TextEditingController(text: '10');
    final rewardCtrl = TextEditingController(text: '10');
    bool submitting = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: StatefulBuilder(
          builder: (ctx, setModalState) {
            final currentCat = _categories.cast<Map<String, dynamic>>().firstWhere((c) => c['id'] == catId);
            final subs = ((currentCat['subcategories'] as List?) ?? []).map((e) => e.toString()).toList();
            final w = int.tryParse(workersCtrl.text.trim()) ?? 0;
            final r = double.tryParse(rewardCtrl.text.trim()) ?? 0;
            final total = w * r;

            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Post New Micro-Job (Client)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: locationType,
                    decoration: const InputDecoration(labelText: 'Location Targeting', border: OutlineInputBorder()),
                    items: const [
                      DropdownMenuItem(value: 'international', child: Text('International (All Countries)')),
                      DropdownMenuItem(value: 'specific', child: Text('Specific Countries / Zones')),
                    ],
                    onChanged: (v) => setModalState(() => locationType = v ?? 'international'),
                  ),
                  if (locationType == 'specific' && _countryZones.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 170),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: ListView(
                        shrinkWrap: true,
                        children: _countryZones.entries.map((entry) {
                          final countries = (entry.value as List).map((e) => e.toString()).toList();
                          return ExpansionTile(
                            dense: true,
                            title: Text('${entry.key} (${countries.length})', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                            children: [
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: countries.map((c) {
                                  final isSel = selectedCountries.contains(c);
                                  return FilterChip(
                                    label: Text(c, style: const TextStyle(fontSize: 11)),
                                    selected: isSel,
                                    onSelected: (val) => setModalState(() {
                                      if (val) {
                                        selectedCountries.add(c);
                                      } else {
                                        selectedCountries.remove(c);
                                      }
                                    }),
                                  );
                                }).toList(),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'Selected (${selectedCountries.length}): ${selectedCountries.take(5).join(', ')}${selectedCountries.length > 5 ? '...' : ''}',
                        style: TextStyle(fontSize: 11, color: Colors.green.shade800, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    initialValue: catId,
                    decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder()),
                    items: _categories.map((raw) {
                      final c = raw as Map<String, dynamic>;
                      return DropdownMenuItem<int>(value: c['id'] as int, child: Text(c['name'].toString()));
                    }).toList(),
                    onChanged: (v) => setModalState(() {
                      catId = v ?? catId;
                      subName = null;
                    }),
                  ),
                  if (subs.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: subs.contains(subName) ? subName : subs.first,
                      decoration: const InputDecoration(labelText: 'Subcategory', border: OutlineInputBorder()),
                      items: subs.map((s) => DropdownMenuItem<String>(value: s, child: Text(s, overflow: TextOverflow.ellipsis))).toList(),
                      onChanged: (v) => setModalState(() => subName = v),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Job Title', border: OutlineInputBorder())),
                  const SizedBox(height: 10),
                  TextField(controller: urlCtrl, decoration: const InputDecoration(labelText: 'Target URL (Optional)', border: OutlineInputBorder())),
                  const SizedBox(height: 10),
                  TextField(controller: descCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Description', border: OutlineInputBorder())),
                  const SizedBox(height: 10),
                  TextField(controller: instCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Step-by-Step Instructions', border: OutlineInputBorder())),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: workersCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setModalState(() {}),
                          decoration: const InputDecoration(labelText: 'Workers', border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: rewardCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setModalState(() {}),
                          decoration: const InputDecoration(labelText: 'Reward (BDT)', border: OutlineInputBorder()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(8)),
                    child: Text(
                      'Total Budget: ৳${total.toStringAsFixed(2)}  •  Available Wallet: ৳${((_dash['available_balance'] as num?) ?? 0).toStringAsFixed(2)}',
                      style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green.shade900),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: submitting
                        ? null
                        : () async {
                            setModalState(() => submitting = true);
                            try {
                              final res = await ApiClient.post('/client/jobs', {
                                'location_type': locationType,
                                'target_countries': locationType == 'specific' ? selectedCountries.toList() : [],
                                'task_category_id': catId,
                                'subcategory_name': subName ?? (subs.isNotEmpty ? subs.first : null),
                                'title': titleCtrl.text.trim(),
                                'reference_url': urlCtrl.text.trim().isEmpty ? null : urlCtrl.text.trim(),
                                'description': descCtrl.text.trim(),
                                'instructions': instCtrl.text.trim(),
                                'worker_limit': w,
                                'reward_amount': r,
                              });
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(res['message']?.toString() ?? 'Job posted!'), backgroundColor: Colors.green.shade700),
                                );
                                _load();
                              }
                            } catch (e) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(e.toString()), backgroundColor: Colors.red.shade700),
                                );
                              }
                            } finally {
                              if (ctx.mounted) setModalState(() => submitting = false);
                            }
                          },
                    child: const Text('Publish Job (Submit for Admin Approval)'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Client Dashboard')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF4F46E5),
        foregroundColor: Colors.white,
        onPressed: _openPostJobModal,
        icon: const Icon(Icons.add),
        label: const Text('Post Job'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Client Dashboard', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                            Text('Post micro-jobs using your wallet balance.', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                          ],
                        ),
                      ),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: const Color(0xFF4F46E5)),
                        onPressed: _openPostJobModal,
                        icon: const Icon(Icons.add, size: 17),
                        label: const Text('Post Job', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text('Wallet Overview', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                  const SizedBox(height: 8),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 1.75,
                    children: [
                      _box('Available Balance', '৳${((_dash['available_balance'] as num?) ?? 0).toStringAsFixed(2)}', const Color(0xFF2563EB)),
                      _box('Locked in Jobs', '৳${((_dash['locked_in_jobs'] as num?) ?? 0).toStringAsFixed(2)}', const Color(0xFFD97706)),
                      _box('Total Spent', '৳${((_dash['total_spent'] as num?) ?? 0).toStringAsFixed(2)}', const Color(0xFF0F172A)),
                      _box('Active Jobs', '${_dash['active_jobs'] ?? 0} / ${_dash['max_active_jobs'] ?? 5}', const Color(0xFF059669)),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const Text('Recent Posted Jobs', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                  const SizedBox(height: 8),
                  if (_jobs.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: [
                            const Text('No jobs posted yet.', style: TextStyle(color: Color(0xFF64748B))),
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: _openPostJobModal,
                              child: const Text('Post your first Micro-Job →', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF047857))),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ..._jobs.map((raw) {
                    final j = raw as Map<String, dynamic>;
                    return Card(
                      child: ListTile(
                        title: Text(j['title']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('Budget: ৳${j['total_budget']} • Workers: ${j['approved_submissions_count'] ?? 0}/${j['worker_limit'] ?? 0}'),
                        trailing: Chip(label: Text(j['approval_status']?.toString().toUpperCase() ?? '', style: const TextStyle(fontSize: 10))),
                      ),
                    );
                  }),
                ],
              ),
            ),
    );
  }

  Widget _box(String label, String val, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
            const SizedBox(height: 4),
            Text(val, style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
      ),
    );
  }
}
