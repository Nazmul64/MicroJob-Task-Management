import 'package:flutter/material.dart';

/// Cross-platform network image that uses HTML `<img>` elements on Flutter Web
/// (`WebHtmlElementStrategy.prefer`) so images load cleanly on Chrome without
/// triggering XHR CORS blocks, while decoding natively on Android/iOS.
class RemoteImage extends StatelessWidget {
  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Widget Function(BuildContext, Object, StackTrace?)? errorBuilder;

  const RemoteImage(
    this.url, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.errorBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return Image.network(
      url,
      width: width,
      height: height,
      fit: fit,
      webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
      errorBuilder: errorBuilder,
    );
  }
}
