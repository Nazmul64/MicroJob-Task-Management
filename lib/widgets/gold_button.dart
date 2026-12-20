import 'package:flutter/material.dart';

/// Metallic gold pill CTA button matching the Website `.btn-gold` style
/// and the slider banner CTA button palette.
class GoldButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final String label;
  final IconData? icon;
  final bool loading;
  final EdgeInsetsGeometry padding;

  const GoldButton({
    super.key,
    required this.onPressed,
    required this.label,
    this.icon,
    this.loading = false,
    this.padding = const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
  });

  static const Color textDark = Color(0xFF2B1B04);
  static const Color borderGold = Color(0xFFFCE8A4);
  static const Color dotGold = Color(0xFFEFC963);

  static const LinearGradient gradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xFFF7E199),
      Color(0xFFDFB44B),
      Color(0xFFB98924),
    ],
    stops: [0.0, 0.55, 1.0],
  );

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null || loading;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderGold, width: 1.0),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFD9A638).withValues(alpha: disabled ? 0.15 : 0.42),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.45),
            blurRadius: 0,
            offset: const Offset(0, 1),
            spreadRadius: 0,
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: disabled ? null : onPressed,
          borderRadius: BorderRadius.circular(999),
          splashColor: const Color(0xFF2B1B04).withValues(alpha: 0.12),
          highlightColor: const Color(0xFFFCE8A4).withValues(alpha: 0.25),
          child: Opacity(
            opacity: disabled && !loading ? 0.65 : 1.0,
            child: Padding(
              padding: padding,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.max,
                children: loading
                    ? const [
                        SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: textDark,
                          ),
                        ),
                      ]
                    : [
                        if (icon != null) ...[
                          Icon(icon, size: 18, color: textDark),
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: Text(
                            label,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: textDark,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              letterSpacing: 0.15,
                            ),
                          ),
                        ),
                      ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
