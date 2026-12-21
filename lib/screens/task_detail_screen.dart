import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/api_client.dart';
import '../core/app_toast.dart';
import '../widgets/remote_image.dart';
import 'submissions_screen.dart';

class TaskDetailScreen extends StatefulWidget {
  final Map<String, dynamic> task;
  final bool isFreeTrial;
  const TaskDetailScreen({super.key, required this.task, this.isFreeTrial = false});

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  final _notesCtrl = TextEditingController();
  final List<UploadFile> _selectedFiles = [];
  bool _submitting = false;
  bool _starting = false;

  Timer? _countdownTimer;
  int _remainingSeconds = 0;
  String? _visitToken;
  DateTime? _detectedAt;
  bool _actionStarted = false;
  bool _timerCompleted = false;
  bool _adClicked = false;

  int get _requiredStaySeconds => (widget.task['required_stay_seconds'] as int?) ?? 0;
  bool get _requiresAdClick => widget.task['requires_ad_click'] == true;
  String get _evidenceType => (widget.task['required_evidence_type'] as String?) ?? 'screenshot';
  bool get _allowMultiple => widget.task['allow_multiple_evidence'] == true;
  String get _refUrl => widget.task['reference_url']?.toString() ?? '';

  String get _detectedPlatform {
    final u = _refUrl.toLowerCase();
    if (u.contains('youtube.com') || u.contains('youtu.be')) return 'youtube';
    if (u.contains('facebook.com') || u.contains('fb.com') || u.contains('fb.watch')) return 'facebook';
    return 'website';
  }

  String get _platformLabel {
    final pType = widget.task['platform_type']?.toString() ?? '';
    if (pType == 'youtube_subscribe') return 'YouTube Channel Subscribe';
    if (pType == 'youtube_watch') return 'YouTube Video Watch';
    if (pType == 'facebook_follow') return 'Facebook Page Follow';
    if (pType == 'facebook_like') return 'Facebook Post Like';
    if (pType == 'facebook_comment') return 'Facebook Post Comment';
    if (pType == 'facebook_share') return 'Facebook Post Share';
    if (_detectedPlatform == 'youtube') return 'YouTube Channel Subscribe';
    if (_detectedPlatform == 'facebook') return 'Facebook Page Follow';
    return 'Website Task';
  }

  bool get _needsStep1 => _requiredStaySeconds > 0 || ((_detectedPlatform == 'youtube' || _detectedPlatform == 'facebook') && _refUrl.isNotEmpty);

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _openReferenceUrl() async {
    if (_refUrl.isEmpty) return;
    final uri = Uri.tryParse(_refUrl);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _startActionDetection() async {
    setState(() => _starting = true);
    try {
      final res = await ApiClient.post('/tasks/${widget.task['id']}/start', {});
      final alloc = res['allocation'] as Map<String, dynamic>;
      _visitToken = alloc['visit_token'] as String?;

      await _openReferenceUrl();

      _countdownTimer?.cancel();
      if (!mounted) return;
      setState(() {
        _actionStarted = true;
        _detectedAt = DateTime.now();
        _remainingSeconds = _requiredStaySeconds;
        _timerCompleted = _requiredStaySeconds == 0;
      });

      if (_requiredStaySeconds > 0) {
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
      }
      if (mounted) {
        AppToast.show(context, type: AppToastType.success, title: 'Visit Detected!', message: 'Follow the instructions and upload your proof when ready.');
      }
    } catch (e) {
      if (mounted) {
        AppToast.show(context, type: AppToastType.error, title: 'Task Alert', message: e.toString());
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _clickSponsoredAd() async {
    try {
      final adUrl = widget.task['ad_url'] as String?;
      if (adUrl != null && adUrl.isNotEmpty) {
        final uri = Uri.tryParse(adUrl);
        if (uri != null) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      }
      await ApiClient.post('/tasks/${widget.task['id']}/ad-click', {});
      if (mounted) {
        setState(() => _adClicked = true);
        AppToast.show(context, type: AppToastType.success, title: 'Ad Verified!', message: 'Sponsored Ad click verified! Now upload screenshot or claim reward.');
      }
    } catch (e) {
      if (mounted) {
        AppToast.show(context, type: AppToastType.error, title: 'Error', message: e.toString());
      }
    }
  }

  Future<void> _pickProof() async {
    final picker = ImagePicker();
    if (_allowMultiple) {
      final images = await picker.pickMultiImage();
      if (images.isNotEmpty) {
        final uploads = <UploadFile>[];
        for (final x in images) {
          uploads.add(UploadFile(name: x.name.isNotEmpty ? x.name : 'proof.jpg', bytes: await x.readAsBytes()));
        }
        setState(() => _selectedFiles.addAll(uploads));
      }
    } else {
      final img = await picker.pickImage(source: ImageSource.gallery);
      if (img != null) {
        final upload = UploadFile(name: img.name.isNotEmpty ? img.name : 'proof.jpg', bytes: await img.readAsBytes());
        setState(() {
          _selectedFiles
            ..clear()
            ..add(upload);
        });
      }
    }
  }

  Future<void> _pickPdfOrImage() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'pdf'],
    );
    if (files.isNotEmpty) {
      final picked = <UploadFile>[];
      for (final pf in files) {
        final bytes = await pf.readAsBytes();
        if (bytes.isNotEmpty) {
          picked.add(UploadFile(name: pf.name.isNotEmpty ? pf.name : 'proof.pdf', bytes: bytes));
        }
      }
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
    final needsFile = ['screenshot', 'pdf', 'screenshot_or_pdf'].contains(_evidenceType);
    if (needsFile && _selectedFiles.isEmpty) {
      AppToast.show(context, type: AppToastType.warning, title: 'Proof Required', message: 'Please select a screenshot proof before submitting.');
      return;
    }

    setState(() => _submitting = true);
    try {
      final fields = <String, String>{};
      if (_notesCtrl.text.trim().isNotEmpty) fields['user_notes'] = _notesCtrl.text.trim();
      if (_visitToken != null) fields['visit_token'] = _visitToken!;

      final res = await ApiClient.postMultipart(
        '/tasks/${widget.task['id']}/submit',
        fields: fields,
        files: _selectedFiles,
      );

      if (mounted) {
        AppToast.show(
          context,
          type: AppToastType.success,
          title: 'Submitted!',
          message: res['message']?.toString() ?? 'Task submitted successfully! Your screenshot is now in Admin Review.',
        );
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => Scaffold(
              appBar: AppBar(title: const Text('My Task Submissions')),
              body: const SubmissionsScreen(),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.show(context, type: AppToastType.error, title: 'Submit Failed', message: e.toString());
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String _formatMMSS(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.task;
    final needsFile = ['screenshot', 'pdf', 'screenshot_or_pdf'].contains(_evidenceType);
    final reward = ((t['reward_amount'] as num?) ?? 0).toDouble();
    final maxKb = ((t['max_evidence_size_kb'] as num?) ?? 5120).toDouble();
    final imgUrl = t['image_url'] as String?;

    final canSubmitNow = (!_needsStep1 || _actionStarted) &&
        (_requiredStaySeconds <= 0 || _timerCompleted) &&
        (!_requiresAdClick || _adClicked);

    final step1BtnLabel = _detectedPlatform == 'facebook'
        ? '▶ Open Facebook & Start Detection'
        : (_detectedPlatform == 'youtube' && _requiredStaySeconds > 0
            ? '▶ Start Watch Timer (${_requiredStaySeconds}s)'
            : (_detectedPlatform == 'youtube'
                ? '▶ Open YouTube & Start Detection'
                : '▶ Start Task Timer (${_requiredStaySeconds}s)'));

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(title: const Text('Task Details')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Main Task Card (Exact Website Left Column)
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (imgUrl != null && imgUrl.isNotEmpty)
                  RemoteImage(imgUrl, width: double.infinity, fit: BoxFit.contain, errorBuilder: (_, _, _) => const SizedBox.shrink()),
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _badge(t['category']?.toString() ?? 'General Task', const Color(0xFFEEF2FF), const Color(0xFF4338CA)),
                          _badge(_platformLabel, const Color(0xFFF1F5F9), const Color(0xFF334155)),
                          if (widget.isFreeTrial) _badge('Free Trial Eligible', const Color(0xFFFEF3C7), const Color(0xFF92400E)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              t['title']?.toString() ?? '',
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF0F172A)),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFA7F3D0)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                const Text('REWARD', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Color(0xFF047857))),
                                Text(
                                  '৳${reward.toStringAsFixed(2)}',
                                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF059669)),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if ((t['description'] as String?)?.isNotEmpty == true) ...[
                        const SizedBox(height: 14),
                        const Text('DESCRIPTION', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF94A3B8), letterSpacing: 0.6)),
                        const SizedBox(height: 4),
                        Text(t['description'].toString(), style: const TextStyle(fontSize: 13, color: Color(0xFF334155), height: 1.4)),
                      ],
                      if ((t['instructions'] as String?)?.isNotEmpty == true) ...[
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('STEP-BY-STEP INSTRUCTIONS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.6)),
                              const SizedBox(height: 6),
                              Text(t['instructions'].toString(), style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B), height: 1.45)),
                            ],
                          ),
                        ),
                      ],
                      if (_refUrl.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEEF2FF),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFC7D2FE)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Target Link (${_detectedPlatform[0].toUpperCase()}${_detectedPlatform.substring(1)})',
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF3730A3)),
                                    ),
                                    Text(_refUrl, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Color(0xFF4F46E5))),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF4F46E5),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                ),
                                onPressed: _openReferenceUrl,
                                child: Text(
                                  'Open ${_detectedPlatform[0].toUpperCase()}${_detectedPlatform.substring(1)} Link ↗',
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        childAspectRatio: 2.6,
                        children: [
                          _metaBox('Evidence Type', _evidenceType.replaceAll('_', ' ')),
                          _metaBox('Verification', t['verification_method'] == 'auto_timer' ? 'Auto Timer' : 'Detection + Admin Review'),
                          _metaBox('Watch / Stay Time', _requiredStaySeconds > 0 ? '${_requiredStaySeconds}s' : 'Instant'),
                          _metaBox('Max File Size', '${(maxKb / 1024).toStringAsFixed(1)} MB'),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Step 1: Action Detection Card (Exact Website Right Column)
          if (_needsStep1) ...[
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Step 1: Action Detection', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: Color(0xFF0F172A))),
                      _badge(
                        !_actionStarted ? 'Not Started' : (_remainingSeconds > 0 ? 'Tracking Timer' : 'Verified ✓'),
                        (_actionStarted && _remainingSeconds <= 0) ? const Color(0xFFD1FAE5) : const Color(0xFFFEF3C7),
                        (_actionStarted && _remainingSeconds <= 0) ? const Color(0xFF047857) : const Color(0xFFB45309),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (!_actionStarted) ...[
                    Text(
                      _detectedPlatform == 'facebook'
                          ? 'Click below to open the Facebook page and record your visit automatically. Then follow the page and take a screenshot.'
                          : (_detectedPlatform == 'youtube'
                              ? 'Click below to open the YouTube channel/video and record your visit automatically. Then subscribe/watch and take a screenshot.'
                              : 'Click below to start the $_requiredStaySeconds-second verification timer.'),
                      style: const TextStyle(fontSize: 12, color: Color(0xFF475569), height: 1.4),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFF59E0B),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: _starting ? null : _startActionDetection,
                      child: _starting
                          ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(step1BtnLabel, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Colors.white)),
                    ),
                  ] else ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFA7F3D0)),
                      ),
                      child: Text(
                        '✓ ${_detectedPlatform[0].toUpperCase()}${_detectedPlatform.substring(1)} visit detected at ${_detectedAt != null ? DateFormat('hh:mm:ss a').format(_detectedAt!) : ''}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF065F46)),
                      ),
                    ),
                    if (_requiredStaySeconds > 0 && _remainingSeconds > 0) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(color: const Color(0xFF0F172A), borderRadius: BorderRadius.circular(12)),
                        child: Column(
                          children: [
                            const Text('Watch / Stay Time Remaining', style: TextStyle(fontSize: 11, color: Colors.white70)),
                            const SizedBox(height: 2),
                            Text(_formatMMSS(_remainingSeconds), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white, fontFamily: 'monospace')),
                          ],
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          // Post-Timer Sponsored Ad Card
          if (_requiresAdClick && _timerCompleted) ...[
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFFCD34D), width: 1.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(t['ad_title']?.toString() ?? 'Sponsored Ad — Click to Unlock Reward', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                  const SizedBox(height: 8),
                  if (_adClicked)
                    const Text('✓ Sponsored Ad click verified!', style: TextStyle(color: Color(0xFF047857), fontWeight: FontWeight.bold))
                  else
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD97706)),
                      onPressed: _clickSponsoredAd,
                      icon: const Icon(Icons.ads_click),
                      label: const Text('Click Sponsored Ad & Continue ↗'),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          // Step 2: Upload Screenshot Proof Card (Exact Website Style)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _needsStep1 ? 'Step 2: Upload Screenshot Proof' : 'Submit Task Proof',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: Color(0xFF0F172A)),
                ),
                const SizedBox(height: 3),
                Text(
                  needsFile
                      ? 'Upload your screenshot proof. Once approved, ৳${reward.toStringAsFixed(2)} will be added to your wallet.'
                      : 'Complete the timer and click submit to claim your reward.',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
                if (needsFile) ...[
                  const SizedBox(height: 14),
                  const Text('Upload Screenshots / Files *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: _pickProof,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFCBD5E1), width: 1.5),
                      ),
                      child: Column(
                        children: [
                          const Icon(Icons.photo_library_outlined, size: 32, color: Color(0xFF94A3B8)),
                          const SizedBox(height: 6),
                          const Text('Tap to select screenshot / file', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF4F46E5))),
                          const SizedBox(height: 2),
                          Text(
                            'Max ${(maxKb / 1024).toStringAsFixed(1)}MB • ${_allowMultiple ? 'Multiple allowed' : 'Single file'}',
                            style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_evidenceType != 'screenshot') ...[
                    const SizedBox(height: 6),
                    TextButton.icon(onPressed: _pickPdfOrImage, icon: const Icon(Icons.attach_file, size: 16), label: const Text('Or pick PDF / Image')),
                  ],
                  if (_selectedFiles.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _selectedFiles.map((f) {
                        return Chip(
                          label: Text(f.name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                          onDeleted: () => setState(() => _selectedFiles.remove(f)),
                        );
                      }).toList(),
                    ),
                  ],
                ],
                const SizedBox(height: 14),
                const Text('Notes (Optional)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                const SizedBox(height: 6),
                TextField(
                  controller: _notesCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: 'Add your YouTube/Facebook account name or notes...',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: canSubmitNow ? const Color(0xFF4F46E5) : const Color(0xFFCBD5E1),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: (_submitting || !canSubmitNow) ? null : _submitTask,
                  child: _submitting
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(
                          _needsStep1 && !_actionStarted
                              ? 'Complete Step 1 First to Unlock Upload'
                              : (_remainingSeconds > 0
                                  ? 'Wait ${_formatMMSS(_remainingSeconds)} to Submit...'
                                  : (_requiresAdClick && !_adClicked
                                      ? 'Click the Sponsored Ad Above to Unlock'
                                      : (needsFile ? 'Submit Screenshot for Admin Review' : 'Complete & Claim Reward'))),
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _badge(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg)),
    );
  }

  Widget _metaBox(String label, String val) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8)), maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(val, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
