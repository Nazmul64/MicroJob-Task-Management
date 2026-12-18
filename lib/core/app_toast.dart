import 'dart:async';
import 'package:flutter/material.dart';

enum AppToastType { success, error, warning, info }

class AppToast {
  static OverlayEntry? _activeEntry;
  static Timer? _activeTimer;

  static void show(
    BuildContext context, {
    required String title,
    required String message,
    AppToastType type = AppToastType.info,
    Duration duration = const Duration(seconds: 4),
  }) {
    dismiss();

    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;

    final Color accent;
    final Color bgTint;
    final IconData icon;
    switch (type) {
      case AppToastType.success:
        accent = Colors.green.shade700;
        bgTint = Colors.green.shade50;
        icon = Icons.check_circle_rounded;
        break;
      case AppToastType.error:
        accent = Colors.red.shade700;
        bgTint = Colors.red.shade50;
        icon = Icons.error_rounded;
        break;
      case AppToastType.warning:
        accent = Colors.amber.shade800;
        bgTint = Colors.amber.shade50;
        icon = Icons.warning_amber_rounded;
        break;
      case AppToastType.info:
        accent = Colors.indigo.shade700;
        bgTint = Colors.indigo.shade50;
        icon = Icons.info_rounded;
        break;
    }

    _activeEntry = OverlayEntry(
      builder: (ctx) => Material(
        color: Colors.black38,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: dismiss,
          child: Center(
            child: GestureDetector(
              onTap: () {},
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 28),
                constraints: const BoxConstraints(maxWidth: 380),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.22),
                      blurRadius: 28,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 54,
                                height: 54,
                                decoration: BoxDecoration(
                                  color: bgTint,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: accent.withValues(alpha: 0.35), width: 2),
                                ),
                                child: Icon(icon, color: accent, size: 30),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                title,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                message,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.45,
                                  color: Color(0xFF475569),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Positioned(
                          top: 8,
                          right: 8,
                          child: IconButton(
                            onPressed: dismiss,
                            icon: const Icon(Icons.close, size: 18, color: Color(0xFF64748B)),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ],
                    ),
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 1.0, end: 0.0),
                      duration: duration,
                      builder: (_, value, __) => LinearProgressIndicator(
                        value: value,
                        minHeight: 4,
                        color: accent,
                        backgroundColor: Colors.grey.shade200,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    overlay.insert(_activeEntry!);
    _activeTimer = Timer(duration, dismiss);
  }

  static void dismiss() {
    _activeTimer?.cancel();
    _activeTimer = null;
    _activeEntry?.remove();
    _activeEntry = null;
  }
}
