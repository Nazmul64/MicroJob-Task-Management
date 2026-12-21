import 'package:flutter/material.dart';
import '../core/api_client.dart';
import '../core/app_toast.dart';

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
      if (!mounted) return;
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

  Future<void> _openCreateJobWizard() async {
    if (_categories.isEmpty) {
      AppToast.show(context, type: AppToastType.warning, title: 'No Categories', message: 'Categories are not configured yet.');
      return;
    }

    final posted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => _ClientJobWizardScreen(
          availableBalance: ((_dash['available_balance'] as num?) ?? 0).toDouble(),
          activeJobs: ((_dash['active_jobs'] as num?) ?? 0).toInt(),
          maxActiveJobs: ((_dash['max_active_jobs'] as num?) ?? 5).toInt(),
          categories: _categories,
          countryZones: _countryZones,
        ),
      ),
    );
    if (posted == true) {
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Client Dashboard')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF4F46E5),
        foregroundColor: Colors.white,
        onPressed: _openCreateJobWizard,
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
                        onPressed: _openCreateJobWizard,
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
                              onPressed: _openCreateJobWizard,
                              child: const Text('Post your first Micro-Job →', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF047857))),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ..._jobs.map((raw) {
                    final j = raw as Map<String, dynamic>;
                    final status = j['approval_status']?.toString() ?? 'pending_admin';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text(j['title']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(
                          'Budget: ৳${j['total_budget']} • Workers: ${j['approved_submissions_count'] ?? 0}/${j['worker_limit'] ?? 0}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: Chip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: status == 'approved'
                              ? Colors.green.shade50
                              : (status == 'rejected' ? Colors.red.shade50 : Colors.amber.shade50),
                          label: Text(
                            status == 'pending_admin' ? 'PENDING' : status.toUpperCase(),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: status == 'approved'
                                  ? Colors.green.shade800
                                  : (status == 'rejected' ? Colors.red.shade700 : Colors.amber.shade900),
                            ),
                          ),
                        ),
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

/// Exact 4-Step Client Post Job Wizard mirroring `/client/jobs/create` on the Website:
/// 1. Location -> 2. Category & Subcategory -> 3. Job Details & Proof -> 4. Budget & Publish
class _ClientJobWizardScreen extends StatefulWidget {
  final double availableBalance;
  final int activeJobs;
  final int maxActiveJobs;
  final List<dynamic> categories;
  final Map<String, dynamic> countryZones;

  const _ClientJobWizardScreen({
    required this.availableBalance,
    required this.activeJobs,
    required this.maxActiveJobs,
    required this.categories,
    required this.countryZones,
  });

  @override
  State<_ClientJobWizardScreen> createState() => _ClientJobWizardScreenState();
}

class _ClientJobWizardScreenState extends State<_ClientJobWizardScreen> {
  int _step = 0; // 0..3
  String _locationType = 'international';
  final Set<String> _selectedCountries = {};
  int? _selectedCategoryId;
  String? _selectedSubcategory;

  final _titleCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _instCtrl = TextEditingController();
  final _proofLabelCtrl = TextEditingController(text: 'Homepage / Completion screenshot');
  String _proofType = 'screenshot';

  final _workersCtrl = TextEditingController(text: '10');
  final _rewardCtrl = TextEditingController(text: '10');
  final _timerCtrl = TextEditingController(text: '0');
  bool _submitting = false;

  static const _stepTitles = ['1. Location', '2. Category', '3. Details', '4. Budget'];

  @override
  void dispose() {
    _titleCtrl.dispose();
    _urlCtrl.dispose();
    _descCtrl.dispose();
    _instCtrl.dispose();
    _proofLabelCtrl.dispose();
    _workersCtrl.dispose();
    _rewardCtrl.dispose();
    _timerCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final w = int.tryParse(_workersCtrl.text.trim()) ?? 0;
    final r = double.tryParse(_rewardCtrl.text.trim()) ?? 0;
    final timer = int.tryParse(_timerCtrl.text.trim()) ?? 0;

    setState(() => _submitting = true);
    try {
      final res = await ApiClient.post('/client/jobs', {
        'location_type': _locationType,
        'target_countries': _locationType == 'specific' ? _selectedCountries.toList() : [],
        'task_category_id': _selectedCategoryId,
        'subcategory_name': _selectedSubcategory,
        'title': _titleCtrl.text.trim(),
        'reference_url': _urlCtrl.text.trim().isEmpty ? null : _urlCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'instructions': _instCtrl.text.trim(),
        'worker_limit': w,
        'reward_amount': r,
        'required_stay_seconds': timer,
        'proof_requirements': [
          {
            'type': _proofType,
            'label': _proofLabelCtrl.text.trim().isEmpty ? 'Proof screenshot' : _proofLabelCtrl.text.trim(),
          },
        ],
      });
      if (mounted) {
        AppToast.show(context, type: AppToastType.success, title: 'Job Submitted!', message: res['message']?.toString() ?? 'Submitted for Admin approval.');
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        AppToast.show(context, type: AppToastType.error, title: 'Failed', message: e.toString());
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _nextStep() {
    if (_step == 0 && _locationType == 'specific' && _selectedCountries.isEmpty) {
      AppToast.show(context, type: AppToastType.warning, title: 'Select Country', message: 'Please select at least one target country.');
      return;
    }
    if (_step == 1 && _selectedCategoryId == null) {
      AppToast.show(context, type: AppToastType.warning, title: 'Select Category', message: 'Please select a category first.');
      return;
    }
    if (_step == 2 && (_titleCtrl.text.trim().isEmpty || _descCtrl.text.trim().isEmpty || _instCtrl.text.trim().isEmpty)) {
      AppToast.show(context, type: AppToastType.warning, title: 'Required Fields', message: 'Please fill Title, Description, and Instructions.');
      return;
    }
    setState(() => _step++);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create New Job — MicroJob')),
      body: Column(
        children: [
          // Top Step Progress Bar
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: List.generate(4, (i) {
                final active = i == _step;
                final done = i < _step;
                return Expanded(
                  child: GestureDetector(
                    onTap: i < _step ? () => setState(() => _step = i) : null,
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: active ? const Color(0xFF059669) : (done ? const Color(0xFFECFDF5) : const Color(0xFFF1F5F9)),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: active ? const Color(0xFF059669) : (done ? const Color(0xFFA7F3D0) : const Color(0xFFE2E8F0)),
                        ),
                      ),
                      child: Text(
                        _stepTitles[i],
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: active ? Colors.white : (done ? const Color(0xFF047857) : const Color(0xFF64748B)),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_step == 0) _buildLocationStep(),
                  if (_step == 1) _buildCategoryStep(),
                  if (_step == 2) _buildDetailsStep(),
                  if (_step == 3) _buildBudgetStep(),
                ],
              ),
            ),
          ),
          // Sticky Bottom Navigation Bar
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: Row(
              children: [
                if (_step > 0)
                  OutlinedButton(
                    onPressed: () => setState(() => _step--),
                    child: const Text('← Previous'),
                  ),
                const Spacer(),
                if (_step < 3)
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF059669)),
                    onPressed: _nextStep,
                    child: const Text('Next →', style: TextStyle(fontWeight: FontWeight.bold)),
                  )
                else
                  Builder(builder: (context) {
                    final w = int.tryParse(_workersCtrl.text.trim()) ?? 0;
                    final r = double.tryParse(_rewardCtrl.text.trim()) ?? 0;
                    final total = w * r;
                    final insufficient = total > widget.availableBalance || total <= 0;
                    return FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFF059669)),
                      onPressed: (_submitting || insufficient) ? null : _submit,
                      child: _submitting
                          ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Text('Publish Job (Submit for Approval)'),
                    );
                  }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Location Targeting', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        const Text('Choose where you want to target workers for this job.', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: () => setState(() => _locationType = 'international'),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _locationType == 'international' ? const Color(0xFFECFDF5) : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _locationType == 'international' ? const Color(0xFF059669) : const Color(0xFFCBD5E1),
                      width: _locationType == 'international' ? 2 : 1,
                    ),
                  ),
                  child: const Column(
                    children: [
                      Text('🌐 International', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      SizedBox(height: 3),
                      Text('All countries', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: InkWell(
                onTap: () => setState(() => _locationType = 'specific'),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _locationType == 'specific' ? const Color(0xFFECFDF5) : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _locationType == 'specific' ? const Color(0xFF059669) : const Color(0xFFCBD5E1),
                      width: _locationType == 'specific' ? 2 : 1,
                    ),
                  ),
                  child: const Column(
                    children: [
                      Text('📍 Specific Countries', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      SizedBox(height: 3),
                      Text('Select zones/countries', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        if (_locationType == 'specific') ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              _selectedCountries.isEmpty
                  ? 'No country is selected'
                  : 'Selected (${_selectedCountries.length}): ${_selectedCountries.take(6).join(', ')}${_selectedCountries.length > 6 ? '...' : ''}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _selectedCountries.isEmpty ? const Color(0xFF64748B) : const Color(0xFF047857),
              ),
            ),
          ),
          const SizedBox(height: 10),
          ...widget.countryZones.entries.map((entry) {
            final countries = (entry.value as List).map((e) => e.toString()).toList();
            final allSelected = countries.isNotEmpty && countries.every(_selectedCountries.contains);
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ExpansionTile(
                title: Row(
                  children: [
                    Checkbox(
                      value: allSelected,
                      onChanged: (v) => setState(() {
                        if (v == true) {
                          _selectedCountries.addAll(countries);
                        } else {
                          _selectedCountries.removeAll(countries);
                        }
                      }),
                    ),
                    Expanded(
                      child: Text(
                        '${entry.key} (${countries.length} countries)',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: countries.map((c) {
                        final sel = _selectedCountries.contains(c);
                        return FilterChip(
                          label: Text(c, style: const TextStyle(fontSize: 11)),
                          selected: sel,
                          selectedColor: const Color(0xFFD1FAE5),
                          onSelected: (val) => setState(() {
                            if (val) {
                              _selectedCountries.add(c);
                            } else {
                              _selectedCountries.remove(c);
                            }
                          }),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _buildCategoryStep() {
    final selectedCat = widget.categories
        .cast<Map<String, dynamic>?>()
        .firstWhere((c) => c?['id'] == _selectedCategoryId, orElse: () => null);
    final subs = ((selectedCat?['subcategories'] as List?) ?? []).map((e) => e.toString()).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Category Selection', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        const Text('Choose a category and subcategory for your job.', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
        const SizedBox(height: 12),
        if (_selectedCategoryId != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFECFDF5),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFA7F3D0)),
            ),
            child: Text(
              '✓ Selected: ${selectedCat?['name']}${_selectedSubcategory != null ? ' > $_selectedSubcategory' : ''}',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF047857)),
            ),
          ),
        const Text('Categories', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
        const SizedBox(height: 6),
        ...widget.categories.map((raw) {
          final c = raw as Map<String, dynamic>;
          final id = c['id'] as int;
          final cSubs = (c['subcategories'] as List?) ?? [];
          final sel = id == _selectedCategoryId;
          return Card(
            margin: const EdgeInsets.only(bottom: 6),
            color: sel ? const Color(0xFFECFDF5) : Colors.white,
            child: ListTile(
              dense: true,
              title: Text(c['name'].toString(), style: TextStyle(fontWeight: FontWeight.bold, color: sel ? const Color(0xFF065F46) : const Color(0xFF0F172A))),
              trailing: Chip(visualDensity: VisualDensity.compact, label: Text('${cSubs.length}', style: const TextStyle(fontSize: 11))),
              onTap: () => setState(() {
                _selectedCategoryId = id;
                _selectedSubcategory = cSubs.isNotEmpty ? cSubs.first.toString() : null;
              }),
            ),
          );
        }),
        if (subs.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text('Subcategory', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: subs.map((s) {
              final sel = s == _selectedSubcategory;
              return ChoiceChip(
                label: Text(s, style: const TextStyle(fontSize: 12)),
                selected: sel,
                selectedColor: const Color(0xFFD1FAE5),
                onSelected: (_) => setState(() => _selectedSubcategory = s),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }

  Widget _wizardLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
      );

  InputDecoration _wizardInput(String hint) => InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF059669), width: 1.5)),
      );

  Widget _buildDetailsStep() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Job Details & Proof Requirements', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
          const SizedBox(height: 2),
          const Text('Provide clear instructions and proof requirements.', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
          const SizedBox(height: 16),
          _wizardLabel('Job Title *'),
          TextField(controller: _titleCtrl, decoration: _wizardInput('Enter job title')),
          const SizedBox(height: 12),
          _wizardLabel('Target URL (Website / YouTube / Facebook Link)'),
          TextField(controller: _urlCtrl, keyboardType: TextInputType.url, decoration: _wizardInput('https://')),
          const SizedBox(height: 12),
          _wizardLabel('Description *'),
          TextField(controller: _descCtrl, maxLines: 3, decoration: _wizardInput('Describe what the job is about')),
          const SizedBox(height: 12),
          _wizardLabel('Step-by-Step Instructions *'),
          TextField(controller: _instCtrl, maxLines: 3, decoration: _wizardInput('Write clear step-by-step instructions')),
          const SizedBox(height: 14),
          _wizardLabel('Proof Requirements *'),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _proofType,
                  isExpanded: true,
                  decoration: _wizardInput('Select proof type').copyWith(labelText: 'Proof Type'),
                  items: const [
                    DropdownMenuItem(value: 'screenshot', child: Text('Screenshot', overflow: TextOverflow.ellipsis)),
                    DropdownMenuItem(value: 'text', child: Text('Text', overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (v) => setState(() => _proofType = v ?? 'screenshot'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _proofLabelCtrl,
                  decoration: _wizardInput('Homepage / Completion screenshot').copyWith(labelText: 'Proof Instruction'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBudgetStep() {
    final w = int.tryParse(_workersCtrl.text.trim()) ?? 0;
    final r = double.tryParse(_rewardCtrl.text.trim()) ?? 0;
    final total = w * r;
    final insufficient = total > widget.availableBalance;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Budget & Publish', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('Active/Pending Jobs: ${widget.activeJobs} / ${widget.maxActiveJobs} • Total budget is locked from your wallet until Admin approves.', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _workersCtrl,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'Workers Needed *', border: OutlineInputBorder(), fillColor: Colors.white, filled: true),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _rewardCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'Reward / Worker (BDT) *', border: OutlineInputBorder(), fillColor: Colors.white, filled: true),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _timerCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Stay / Watch Timer (Seconds)', border: OutlineInputBorder(), fillColor: Colors.white, filled: true),
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Total Job Budget (Deducted from Wallet)', style: TextStyle(fontSize: 11, color: Colors.white70)),
              const SizedBox(height: 4),
              Text(
                '৳${total.toStringAsFixed(2)}',
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Color(0xFF34D399)),
              ),
              const SizedBox(height: 8),
              Text(
                'Your Wallet Balance: ৳${widget.availableBalance.toStringAsFixed(2)}',
                style: const TextStyle(fontSize: 12, color: Colors.white70),
              ),
              if (insufficient) ...[
                const SizedBox(height: 6),
                const Text(
                  '✕ Insufficient wallet balance. Please deposit money first.',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFFB7185)),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
