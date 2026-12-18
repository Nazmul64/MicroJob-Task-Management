import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/api_client.dart';

class TaskDetailScreen extends StatefulWidget {
  final Map<String, dynamic> task;
  const TaskDetailScreen({super.key, required this.task});

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  final _notesCtrl = TextEditingController();
  final List<File> _selectedFiles = [];
  bool _submitting = false;

  // Website visit timer & Ad-Click state
  Timer? _countdownTimer;
  int _remainingSeconds = 0;
  String? _visitToken;
  bool _actionStarted = false;
  bool _timerCompleted = false;
  bool _adClicked = false;

  int get _requiredStaySeconds => (widget.task['required_stay_seconds'] as int?) ?? 0;
  bool get _requiresAdClick => widget.task['requires_ad_click'] == true;
  String get _evidenceType => (widget.task['required_evidence_type'] as String?) ?? 'screenshot';
  bool get _allowMultiple => widget.task['allow_multiple_evidence'] == true;

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _openReferenceUrl() async {
    final url = widget.task['reference_url'] as String?;
    if (url == null || url.isEmpty) return;
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _startVisitTimer() async {
    try {
      final res = await ApiClient.post('/tasks/${widget.task['id']}/start', {});
      final alloc = res['allocation'] as Map<String, dynamic>;
      _visitToken = alloc['visit_token'] as String?;

      await _openReferenceUrl();

      _countdownTimer?.cancel();
      setState(() {
        _actionStarted = true;
        _remainingSeconds = _requiredStaySeconds;
        _timerCompleted = _requiredStaySeconds == 0;
      });

      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        if (_remainingSeconds <= 1) {
          timer.cancel();
          setState(() {
            _remainingSeconds = 0;
            _timerCompleted = true;
          });
        } else {
          setState(() => _remainingSeconds--);
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red.shade700),
        );
      }
    }
  }

  Future<void> _clickSponsoredAd() async {
    try {
      final adUrl = widget.task['ad_url'] as String?;
      if (adUrl != null && adUrl.isNotEmpty) {
        final uri = Uri.parse(adUrl);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      }

      await ApiClient.post('/tasks/${widget.task['id']}/ad-click', {});
      setState(() => _adClicked = true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: const Text('Sponsored Ad click verified! Now upload screenshot or claim reward.'), backgroundColor: Colors.green.shade700),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red.shade700),
        );
      }
    }
  }

  Future<void> _pickScreenshot() async {
    final picker = ImagePicker();
    if (_allowMultiple) {
      final images = await picker.pickMultiImage();
      if (images.isNotEmpty) {
        setState(() => _selectedFiles.addAll(images.map((x) => File(x.path))));
      }
    } else {
      final img = await picker.pickImage(source: ImageSource.gallery);
      if (img != null) {
        setState(() {
          _selectedFiles
            ..clear()
            ..add(File(img.path));
        });
      }
    }
  }

  Future<void> _pickFile() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'pdf'],
    );
    if (files.isNotEmpty) {
      final picked = files
          .map((pf) => pf.path)
          .whereType<String>()
          .map((p) => File(p))
          .toList();
      if (picked.isEmpty) return;
      setState(() {
        if (!_allowMultiple) {
          _selectedFiles
            ..clear()
            ..add(picked.first);
        } else {
          _selectedFiles.addAll(picked);
        }
      });
    }
  }

  Future<void> _submitTask() async {
    setState(() => _submitting = true);
    try {
      final fields = <String, String>{};
      if (_notesCtrl.text.trim().isNotEmpty) {
        fields['user_notes'] = _notesCtrl.text.trim();
      }
      if (_visitToken != null) {
        fields['visit_token'] = _visitToken!;
      }

      final res = await ApiClient.postMultipart(
        '/tasks/${widget.task['id']}/submit',
        fields: fields,
        files: _selectedFiles,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['message']?.toString() ?? 'Submitted!'), backgroundColor: Colors.green.shade700),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red.shade700),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.task;
    final needsFile = ['screenshot', 'pdf', 'screenshot_or_pdf'].contains(_evidenceType);
    final isTimerTask = _requiredStaySeconds > 0;

    return Scaffold(
      appBar: AppBar(title: const Text('Task Details')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Chip(label: Text(t['category'] ?? 'Task')),
              const Spacer(),
              Text(
                'Reward: ৳${(t['reward_amount'] ?? 0).toStringAsFixed(2)}',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(t['title'] ?? '', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(t['description'] ?? ''),
          const SizedBox(height: 16),

          // Instructions Card
          Card(
            color: Colors.indigo.shade50,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Instructions', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  const SizedBox(height: 6),
                  Text(t['instructions'] ?? ''),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Reference Link / Timer Action
          if ((t['reference_url'] as String?)?.isNotEmpty == true) ...[
            if (isTimerTask)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Website Stay Requirement: $_requiredStaySeconds seconds', style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 10),
                      if (_remainingSeconds > 0)
                        Text(
                          'Timer running: $_remainingSeconds seconds remaining...',
                          style: const TextStyle(color: Colors.indigo, fontWeight: FontWeight.bold, fontSize: 16),
                        )
                      else if (_timerCompleted)
                        const Text('Timer verified! You can now claim/submit.', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        onPressed: _remainingSeconds > 0 ? null : _startVisitTimer,
                        icon: const Icon(Icons.open_in_new),
                        label: const Text('Start Visit & Timer'),
                      ),
                    ],
                  ),
                ),
              )
            else
              FilledButton.icon(
                onPressed: _startVisitTimer,
                icon: const Icon(Icons.open_in_new),
                label: Text(_actionStarted
                    ? 'Link Visit Detected ✓ (Open Again)'
                    : 'Step 1: Open Link & Detect Visit'),
              ),
            const SizedBox(height: 14),
          ],

          // Post-Timer Sponsored Ad Card
          if (_requiresAdClick && _timerCompleted) ...[
            Card(
              color: Colors.amber.shade50,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      widget.task['ad_title']?.toString() ?? 'Sponsored Ad — Click to Unlock Reward',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    const SizedBox(height: 8),
                    if (_adClicked)
                      const Text('✓ Sponsored Ad click verified!', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold))
                    else
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: Colors.orange.shade700),
                        onPressed: _clickSponsoredAd,
                        icon: const Icon(Icons.ads_click),
                        label: const Text('Click Sponsored Ad & Continue'),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],

          // Evidence Upload Section
          if (needsFile) ...[
            Text(
              'Upload Evidence (${_evidenceType.toUpperCase()} • Max ${t['max_evidence_size_kb']} KB)',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickScreenshot,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Pick Screenshot'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickFile,
                    icon: const Icon(Icons.attach_file),
                    label: const Text('Pick Image/PDF'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _selectedFiles.map((f) {
                final name = f.path.split(Platform.pathSeparator).last;
                return Chip(
                  label: Text(name, overflow: TextOverflow.ellipsis),
                  onDeleted: () => setState(() => _selectedFiles.remove(f)),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
          ],

          TextField(
            controller: _notesCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Notes for Reviewer (Optional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),

          FilledButton(
            onPressed: (_submitting || (isTimerTask && !_timerCompleted) || (_requiresAdClick && !_adClicked)) ? null : _submitTask,
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 15)),
            child: _submitting
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : Text(t['verification_method'] == 'auto_timer' ? 'Complete & Claim Reward' : 'Submit Task for Review'),
          ),
        ],
      ),
    );
  }
}
