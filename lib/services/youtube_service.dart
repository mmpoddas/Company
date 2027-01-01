import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../models.dart';

/// Hybrid Music Engine:
/// - Uses Official YouTube Data API v3 when the user provides their own phone-local API key
///   (fast search + 1-unit Sri Lanka Trending Music chart).
/// - Automatically falls back to youtube_explode_dart when no key is set or quota is exhausted.
/// - Always uses youtube_explode_dart for audio-only stream resolution & offline M4A downloads.
class MishraaYouTubeService {
  final YoutubeExplode _yt = YoutubeExplode();
  final Map<String, ({String url, DateTime expiresAt})> _urlCache = {};

  static const String _ytApiBase = 'https://www.googleapis.com/youtube/v3';

  int _parseIsoDuration(String iso) {
    final m = RegExp(r'^PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?$').firstMatch(iso);
    if (m == null) return 0;
    final h = int.tryParse(m.group(1) ?? '0') ?? 0;
    final min = int.tryParse(m.group(2) ?? '0') ?? 0;
    final sec = int.tryParse(m.group(3) ?? '0') ?? 0;
    return h * 3600 + min * 60 + sec;
  }

  String _pickThumb(Map<String, dynamic>? thumbs, String videoId) {
    if (thumbs != null) {
      for (final k in ['maxres', 'standard', 'high', 'medium', 'default']) {
        final u = thumbs[k]?['url']?.toString() ?? '';
        if (u.isNotEmpty) return u;
      }
    }
    return 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';
  }

  String _unescapeHtml(String s) => s
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>');

  Future<({bool ok, String message})> testApiKey(String apiKey) async {
    final key = apiKey.trim();
    if (key.isEmpty) {
      return (ok: false, message: 'API Key එකක් දාන්න (AIza...).');
    }
    try {
      final uri = Uri.parse(
        '$_ytApiBase/videos?part=snippet&chart=mostPopular&videoCategoryId=10&regionCode=LK&maxResults=1&key=${Uri.encodeQueryComponent(key)}',
      );
      final resp = await http.get(uri).timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        final obj = jsonDecode(resp.body) as Map<String, dynamic>;
        final count = (obj['items'] as List?)?.length ?? 0;
        return (ok: true, message: '✓ Connected! Official YouTube Data API v3 working ($count chart item loaded).');
      }
      final errObj = jsonDecode(resp.body) as Map<String, dynamic>;
      final msg = errObj['error']?['message']?.toString() ?? 'HTTP ${resp.statusCode}';
      return (ok: false, message: '✕ $msg');
    } catch (e) {
      return (ok: false, message: '✕ $e');
    }
  }

  Future<List<MishraaTrack>> _fetchOfficialTrendingLk(String apiKey, {int limit = 20}) async {
    final uri = Uri.parse(
      '$_ytApiBase/videos?part=snippet,contentDetails&chart=mostPopular&videoCategoryId=10&regionCode=LK&maxResults=$limit&key=${Uri.encodeQueryComponent(apiKey.trim())}',
    );
    final resp = await http.get(uri).timeout(const Duration(seconds: 10));
    if (resp.statusCode != 200) {
      throw Exception('YouTube API HTTP ${resp.statusCode}');
    }
    final obj = jsonDecode(resp.body) as Map<String, dynamic>;
    final items = (obj['items'] as List?) ?? const [];
    final out = <MishraaTrack>[];
    for (final raw in items) {
      final item = raw as Map<String, dynamic>;
      final vid = (item['id'] ?? '').toString();
      if (vid.isEmpty) continue;
      final snip = (item['snippet'] as Map<String, dynamic>?) ?? {};
      final cd = (item['contentDetails'] as Map<String, dynamic>?) ?? {};
      out.add(
        MishraaTrack(
          id: 'ytm_$vid',
          title: _unescapeHtml((snip['title'] ?? 'Untitled').toString()),
          artist: _unescapeHtml((snip['channelTitle'] ?? 'YouTube Music').toString()),
          album: 'Sri Lanka Top Music',
          genre: 'Trending LK',
          source: 'ytmusic',
          streamRef: vid,
          artworkUrl: _pickThumb(snip['thumbnails'] as Map<String, dynamic>?, vid),
          durationSec: _parseIsoDuration((cd['duration'] ?? '').toString()),
          downloadable: true,
        ),
      );
    }
    return out;
  }

  Future<List<MishraaTrack>> _searchOfficialApi(String query, String apiKey, {int limit = 18}) async {
    final uri = Uri.parse(
      '$_ytApiBase/search?part=snippet&type=video&videoCategoryId=10&maxResults=$limit&regionCode=LK&q=${Uri.encodeQueryComponent(query.trim())}&key=${Uri.encodeQueryComponent(apiKey.trim())}',
    );
    final resp = await http.get(uri).timeout(const Duration(seconds: 10));
    if (resp.statusCode != 200) {
      throw Exception('YouTube API HTTP ${resp.statusCode}');
    }
    final obj = jsonDecode(resp.body) as Map<String, dynamic>;
    final items = (obj['items'] as List?) ?? const [];
    final out = <MishraaTrack>[];
    for (final raw in items) {
      final item = raw as Map<String, dynamic>;
      final idObj = item['id'] as Map<String, dynamic>?;
      final vid = (idObj?['videoId'] ?? '').toString();
      if (vid.isEmpty) continue;
      final snip = (item['snippet'] as Map<String, dynamic>?) ?? {};
      out.add(
        MishraaTrack(
          id: 'ytm_$vid',
          title: _unescapeHtml((snip['title'] ?? 'Untitled').toString()),
          artist: _unescapeHtml((snip['channelTitle'] ?? 'YouTube Music').toString()),
          album: 'YouTube Data API v3',
          genre: 'Music',
          source: 'ytmusic',
          streamRef: vid,
          artworkUrl: _pickThumb(snip['thumbnails'] as Map<String, dynamic>?, vid),
          durationSec: 0,
          downloadable: true,
        ),
      );
    }
    return out;
  }

  Future<List<MishraaTrack>> discoverByCategory(
    String category, {
    int limit = 18,
    String apiKey = '',
  }) async {
    final key = apiKey.trim();
    if (key.isNotEmpty) {
      try {
        if (category == 'All') {
          final lk = await _fetchOfficialTrendingLk(key, limit: limit);
          if (lk.isNotEmpty) return lk;
        } else {
          final q = _categoryQuery(category);
          final res = await _searchOfficialApi(q, key, limit: limit);
          if (res.isNotEmpty) return res;
        }
      } catch (_) {
        // Fallback seamlessly to youtube_explode_dart on quota/network error
      }
    }
    return searchSongs(_categoryQuery(category), limit: limit);
  }

  String _categoryQuery(String category) => switch (category) {
        'Sinhala' => 'new sinhala songs 2026 trending',
        'Hindi' => 'latest hindi bollywood songs 2026',
        'Tamil' => 'new tamil hit songs 2026',
        'English' => 'new english pop hits 2026',
        'Rap/EDM' => 'trending rap edm bass songs 2026',
        'Acoustic' => 'sinhala unplugged acoustic songs',
        _ => 'trending songs sri lanka 2026',
      };

  Future<List<MishraaTrack>> searchSongs(
    String query, {
    int limit = 20,
    String apiKey = '',
  }) async {
    final clean = query.trim();
    if (clean.isEmpty) return const [];
    final key = apiKey.trim();
    if (key.isNotEmpty) {
      try {
        final official = await _searchOfficialApi(clean, key, limit: limit);
        if (official.isNotEmpty) return official;
      } catch (_) {
        // Automatic fallback to youtube_explode_dart
      }
    }
    final results = await _yt.search.search(clean);
    final tracks = <MishraaTrack>[];
    for (final v in results) {
      final vid = v.id.value;
      tracks.add(
        MishraaTrack(
          id: 'ytm_$vid',
          title: v.title,
          artist: v.author,
          album: 'YouTube Audio',
          genre: 'YouTube',
          source: 'ytmusic',
          streamRef: vid,
          artworkUrl: v.thumbnails.highResUrl,
          durationSec: v.duration?.inSeconds ?? 0,
          downloadable: true,
        ),
      );
      if (tracks.length >= limit) break;
    }
    return tracks;
  }

  Future<String> getAudioStreamUrl(String videoId) async {
    final cached = _urlCache[videoId];
    if (cached != null && DateTime.now().isBefore(cached.expiresAt)) {
      return cached.url;
    }
    final manifest = await _yt.videos.streamsClient.getManifest(videoId);
    final audioOnly = manifest.audioOnly;
    if (audioOnly.isEmpty) {
      throw Exception('No audio stream found for this track.');
    }
    final m4aList = audioOnly.where((s) => s.codec.mimeType.contains('mp4')).toList();
    final best = (m4aList.isNotEmpty ? m4aList : audioOnly.toList())
      ..sort((a, b) => b.bitrate.bitsPerSecond.compareTo(a.bitrate.bitsPerSecond));
    final url = best.first.url.toString();
    _urlCache[videoId] = (url: url, expiresAt: DateTime.now().add(const Duration(minutes: 45)));
    return url;
  }

  Future<File> downloadAudioFile({
    required String videoId,
    required File destination,
    required void Function(double progress) onProgress,
  }) async {
    final manifest = await _yt.videos.streamsClient.getManifest(videoId);
    final audioOnly = manifest.audioOnly;
    if (audioOnly.isEmpty) {
      throw Exception('No downloadable audio stream available.');
    }
    final m4aList = audioOnly.where((s) => s.codec.mimeType.contains('mp4')).toList();
    final streamInfo = (m4aList.isNotEmpty ? m4aList : audioOnly.toList())
      ..sort((a, b) => b.bitrate.bitsPerSecond.compareTo(a.bitrate.bitsPerSecond));
    final chosen = streamInfo.first;
    final totalBytes = chosen.size.totalBytes;

    final tmp = File('${destination.path}.part');
    if (await tmp.exists()) await tmp.delete();
    final sink = tmp.openWrite();
    var received = 0;
    try {
      await for (final chunk in _yt.videos.streamsClient.get(chosen)) {
        sink.add(chunk);
        received += chunk.length;
        if (totalBytes > 0) {
          onProgress((received / totalBytes).clamp(0.0, 1.0));
        }
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
    if (await destination.exists()) await destination.delete();
    await tmp.rename(destination.path);
    onProgress(1.0);
    return destination;
  }

  Future<String> fetchLyrics(String title, String artist) async {
    try {
      final uri = Uri.https('lrclib.net', '/api/get', {
        'track_name': title.trim(),
        'artist_name': artist.trim(),
      });
      final resp = await http.get(uri).timeout(const Duration(seconds: 8));
      if (resp.statusCode != 200) return '';
      final obj = jsonDecode(resp.body) as Map<String, dynamic>;
      final plain = (obj['plainLyrics'] ?? '').toString().trim();
      if (plain.isNotEmpty) return plain;
      final synced = (obj['syncedLyrics'] ?? '').toString();
      return synced.replaceAll(RegExp(r'\[\d+:\d+(?:\.\d+)?\]'), '').trim();
    } catch (_) {
      return '';
    }
  }

  void dispose() => _yt.close();
}
