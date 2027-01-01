import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

class _ProxyTarget {
  const _ProxyTarget({
    required this.url,
    required this.headers,
    required this.mimeType,
    required this.totalBytes,
  });

  final String url;
  final Map<String, String> headers;
  final String mimeType;
  final int totalBytes;
}

/// Lightweight loopback HTTP proxy (127.0.0.1) so ExoPlayer / just_audio
/// streams YouTube audio through Dart's http.Client — the exact HTTP stack
/// that reliably downloads every song without `(0) Source error`.
class LocalStreamProxy {
  HttpServer? _server;
  int _port = 0;
  final Map<String, _ProxyTarget> _targets = {};

  Future<void> _ensureStarted() async {
    if (_server != null) return;
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _port = _server!.port;
    _server!.listen(_handleRequest, onError: (_) {});
  }

  Future<String> registerStream({
    required String key,
    required String url,
    required Map<String, String> headers,
    String mimeType = 'audio/mp4',
    int totalBytes = 0,
  }) async {
    await _ensureStarted();
    final safeKey = key.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    // Keep cache bounded
    if (_targets.length > 40) {
      _targets.remove(_targets.keys.first);
    }
    _targets[safeKey] = _ProxyTarget(
      url: url,
      headers: Map<String, String>.from(headers),
      mimeType: mimeType.isNotEmpty ? mimeType : 'audio/mp4',
      totalBytes: totalBytes,
    );
    final ext = mimeType.contains('webm') ? 'webm' : 'm4a';
    return 'http://127.0.0.1:$_port/stream/$safeKey.$ext';
  }

  Future<void> _handleRequest(HttpRequest req) async {
    final segments = req.uri.pathSegments;
    if (segments.length < 2 || segments.first != 'stream') {
      req.response.statusCode = HttpStatus.notFound;
      await req.response.close();
      return;
    }
    final fileName = segments[1];
    final key = fileName.contains('.') ? fileName.split('.').first : fileName;
    final target = _targets[key];
    if (target == null) {
      req.response.statusCode = HttpStatus.notFound;
      await req.response.close();
      return;
    }

    final client = http.Client();
    try {
      final method = req.method == 'HEAD' ? 'HEAD' : 'GET';
      final upstreamReq = http.Request(method, Uri.parse(target.url));
      upstreamReq.headers.addAll(target.headers);
      final range = req.headers.value(HttpHeaders.rangeHeader);
      if (range != null && range.isNotEmpty) {
        upstreamReq.headers['Range'] = range;
      }

      final upstreamResp = await client.send(upstreamReq).timeout(const Duration(seconds: 20));
      final code = upstreamResp.statusCode;
      req.response.statusCode = (code == 200 || code == 206) ? code : HttpStatus.badGateway;

      final contentType = upstreamResp.headers['content-type'] ?? target.mimeType;
      req.response.headers.set(HttpHeaders.contentTypeHeader, contentType);
      req.response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');

      final contentRange = upstreamResp.headers['content-range'];
      if (contentRange != null && contentRange.isNotEmpty) {
        req.response.headers.set(HttpHeaders.contentRangeHeader, contentRange);
      }

      final contentLength = upstreamResp.headers['content-length'];
      if (contentLength != null && contentLength.isNotEmpty) {
        final parsed = int.tryParse(contentLength);
        if (parsed != null && parsed >= 0) {
          req.response.contentLength = parsed;
        }
      } else if (target.totalBytes > 0 && range == null && code == 200) {
        req.response.contentLength = target.totalBytes;
      }

      if (method == 'HEAD') {
        await req.response.close();
        return;
      }

      await req.response.addStream(upstreamResp.stream);
      await req.response.flush();
      await req.response.close();
    } catch (_) {
      try {
        await req.response.close();
      } catch (_) {}
    } finally {
      client.close();
    }
  }

  Future<void> dispose() async {
    _targets.clear();
    await _server?.close(force: true);
    _server = null;
  }
}
