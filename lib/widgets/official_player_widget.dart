import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Compact Official YouTube IFrame Player used automatically as a reliable
/// fallback when YouTube blocks raw unauthenticated audio extraction (403 / LOGIN_REQUIRED).
class OfficialYouTubeEmbed extends StatefulWidget {
  const OfficialYouTubeEmbed({
    super.key,
    required this.videoId,
    required this.height,
  });

  final String videoId;
  final double height;

  @override
  State<OfficialYouTubeEmbed> createState() => _OfficialYouTubeEmbedState();
}

class _OfficialYouTubeEmbedState extends State<OfficialYouTubeEmbed> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0A0B14))
      ..loadHtmlString(_embedHtml(widget.videoId), baseUrl: 'https://www.youtube-nocookie.com');
  }

  @override
  void didUpdateWidget(covariant OfficialYouTubeEmbed oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoId != widget.videoId) {
      _controller.loadHtmlString(_embedHtml(widget.videoId), baseUrl: 'https://www.youtube-nocookie.com');
    }
  }

  String _embedHtml(String videoId) {
    final safeId = videoId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
    return '''
<!DOCTYPE html>
<html>
<head>
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0">
  <style>
    html, body { margin: 0; padding: 0; width: 100%; height: 100%; background: #0A0B14; overflow: hidden; }
    iframe { width: 100%; height: 100%; border: 0; }
  </style>
</head>
<body>
  <iframe
    src="https://www.youtube-nocookie.com/embed/$safeId?autoplay=1&playsinline=1&rel=0&modestbranding=1"
    allow="autoplay; encrypted-media; picture-in-picture"
    allowfullscreen>
  </iframe>
</body>
</html>
''';
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: WebViewWidget(controller: _controller),
      ),
    );
  }
}
