import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../models.dart';

class ResolvedAudioStream {
  const ResolvedAudioStream({
    required this.url,
    required this.headers,
    required this.totalBytes,
    this.mimeType = 'audio/mp4',
    this.isHls = false,
    this.durationSec = 0,
  });

  final String url;
  final Map<String, String> headers;
  final int totalBytes;
  final String mimeType;
  final bool isHls;
  final int durationSec;
}

/// Pure Native YouTube Music Engine:
/// - Priority #1: Native Android NewPipeExtractor v0.27.1 (built-in Rhino JS signature & n-param solver)
/// - Priority #2: Direct InnerTube audio-only resolver with Range 200/206 verification
/// - Priority #3: Safe youtube_explode_dart fallback (never ciphered TV client)
/// - Discovery: Official YouTube Data API v3 when local key is set, else youtube_explode_dart.
class MishraaYouTubeService {
  final YoutubeExplode _yt = YoutubeExplode();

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

  static final RegExp _videoJunkRe = RegExp(
    r'\b(superstar singer|indian idol|sa re ga ma pa|reality show|live tv|full episode|episode \d+|news|interview|reaction|vlog|promo|trailer|teaser|shorts|#shorts|whatsapp status|status video|tiktok|dance cover|behind the scenes|making of|podcast|comedy|prank|8k video|4k video|movie scene|clip|funny)\b',
    caseSensitive: false,
  );

  static final RegExp _officialLabelRe = RegExp(
    r'(- topic|vevo|saregama|t-series|sony music|zee music|yrf|tips official|speed records|universal music|warner music|columbia|atlantic|m entertainment|torana|sinhala music|official audio|audio)',
    caseSensitive: false,
  );

  int _parseDurationText(String text) {
    final parts = text.trim().split(':').map((e) => int.tryParse(e) ?? -1).toList();
    if (parts.any((e) => e < 0)) return 0;
    if (parts.length == 2) return parts[0] * 60 + parts[1];
    if (parts.length == 3) return parts[0] * 3600 + parts[1] * 60 + parts[2];
    return 0;
  }

  Future<List<MishraaTrack>> _searchViaNewPipeMusic(String query, {int limit = 20}) async {
    try {
      final raw = await _newPipeChannel.invokeMethod<List<dynamic>>(
        'searchMusicSongs',
        {'query': query, 'limit': limit},
      );
      if (raw == null || raw.isEmpty) return const [];
      final out = <MishraaTrack>[];
      for (final item in raw) {
        if (item is! Map) continue;
        final vid = (item['videoId'] ?? '').toString().trim();
        if (vid.isEmpty) continue;
        final title = (item['title'] ?? 'Untitled').toString().trim();
        final artist = (item['artist'] ?? 'YouTube Music').toString().trim();
        final art = (item['artworkUrl'] ?? '').toString().trim();
        final dur = (item['durationSec'] as num?)?.toInt() ?? 0;
        out.add(
          MishraaTrack(
            id: 'ytm_$vid',
            title: title,
            artist: artist,
            album: 'YouTube Music',
            genre: 'Song',
            source: 'ytmusic',
            streamRef: vid,
            artworkUrl: art.isNotEmpty ? art : 'https://i.ytimg.com/vi/$vid/hqdefault.jpg',
            durationSec: dur,
            downloadable: true,
          ),
        );
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  Future<List<MishraaTrack>> _searchViaYtMusicWebRemix(String query, {int limit = 20}) async {
    try {
      final resp = await http
          .post(
            Uri.parse('https://music.youtube.com/youtubei/v1/search?prettyPrint=false'),
            headers: {
              'Content-Type': 'application/json',
              'Origin': 'https://music.youtube.com',
              'Referer': 'https://music.youtube.com/',
              'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
            },
            body: jsonEncode({
              'context': {
                'client': {
                  'clientName': 'WEB_REMIX',
                  'clientVersion': '1.20250101.01.00',
                  'hl': 'en',
                  'gl': 'LK',
                },
              },
              'query': query,
              'params': 'EgWKAQIIAWoKEAkQBRAKEAMQBA%3D%3D',
            }),
          )
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return const [];
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final tabs = (data['contents']?['tabbedSearchResultsRenderer']?['tabs'] as List?) ?? const [];
      if (tabs.isEmpty) return const [];
      final sections = (tabs.first['tabRenderer']?['content']?['sectionListRenderer']?['contents'] as List?) ?? const [];
      final out = <MishraaTrack>[];
      for (final s in sections) {
        final shelf = s['musicShelfRenderer'] as Map<String, dynamic>?;
        if (shelf == null) continue;
        final contents = (shelf['contents'] as List?) ?? const [];
        for (final raw in contents) {
          final it = raw['musicResponsiveListItemRenderer'] as Map<String, dynamic>?;
          if (it == null) continue;
          final vid = (it['playlistItemData']?['videoId'] ?? '').toString().trim();
          if (vid.isEmpty) continue;
          final cols = (it['flexColumns'] as List?) ?? const [];
          if (cols.isEmpty) continue;
          final titleRuns = (cols[0]['musicResponsiveListItemFlexColumnRenderer']?['text']?['runs'] as List?) ?? const [];
          final title = titleRuns.map((r) => (r['text'] ?? '').toString()).join().trim();
          String artist = 'YouTube Music';
          int dur = 0;
          if (cols.length > 1) {
            final subRuns = (cols[1]['musicResponsiveListItemFlexColumnRenderer']?['text']?['runs'] as List?) ?? const [];
            final subParts = subRuns
                .map((r) => (r['text'] ?? '').toString().trim())
                .where((t) => t.isNotEmpty && t != '•')
                .toList();
            if (subParts.isNotEmpty) artist = subParts.first;
            for (final p in subParts.reversed) {
              if (RegExp(r'^\d{1,2}:\d{2}(:\d{2})?$').hasMatch(p)) {
                dur = _parseDurationText(p);
                break;
              }
            }
          }
          final thumbs = (it['thumbnail']?['musicThumbnailRenderer']?['thumbnail']?['thumbnails'] as List?) ?? const [];
          String art = thumbs.isNotEmpty ? (thumbs.last['url'] ?? '').toString() : '';
          if (art.contains('googleusercontent.com') && art.contains('=w')) {
            art = art.replaceAll(RegExp(r'=w\d+-h\d+[^/]*'), '=w544-h544-l90-rj');
          }
          out.add(
            MishraaTrack(
              id: 'ytm_$vid',
              title: title.isNotEmpty ? title : 'Untitled',
              artist: artist,
              album: 'YouTube Music',
              genre: 'Song',
              source: 'ytmusic',
              streamRef: vid,
              artworkUrl: art.isNotEmpty ? art : 'https://i.ytimg.com/vi/$vid/hqdefault.jpg',
              durationSec: dur,
              downloadable: true,
            ),
          );
          if (out.length >= limit) return out;
        }
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  List<MishraaTrack> _filterAndRankSongsOnly(List<MishraaTrack> raw, {int limit = 20}) {
    final seen = <String>{};
    final filtered = <MishraaTrack>[];
    for (final t in raw) {
      if (!seen.add(t.streamRef)) continue;
      if (t.durationSec > 0 && (t.durationSec < 60 || t.durationSec > 720)) continue;
      final hay = '${t.title} ${t.artist}';
      if (_videoJunkRe.hasMatch(hay)) continue;
      filtered.add(t);
    }
    int score(MishraaTrack t) {
      var s = 0;
      final a = t.artist.toLowerCase();
      final ti = t.title.toLowerCase();
      if (a.endsWith('- topic')) s += 100;
      if (_officialLabelRe.hasMatch(a)) s += 40;
      if (ti.contains('audio') || ti.contains('lyrical') || ti.contains('song')) s += 20;
      if (ti.contains('video') && !ti.contains('audio')) s -= 25;
      if (ti.contains('cover') || ti.contains('remix')) s -= 5;
      return s;
    }
    filtered.sort((a, b) => score(b).compareTo(score(a)));
    return filtered.take(limit).toList();
  }

  Future<List<MishraaTrack>> discoverByCategory(
    String category, {
    int limit = 18,
    String apiKey = '',
  }) async {
    final q = _categoryQuery(category);
    final songs = await searchSongs(q, limit: limit, apiKey: apiKey);
    if (songs.isNotEmpty) return songs;
    final key = apiKey.trim();
    if (key.isNotEmpty && category == 'All') {
      try {
        final lk = await _fetchOfficialTrendingLk(key, limit: limit);
        if (lk.isNotEmpty) return _filterAndRankSongsOnly(lk, limit: limit);
      } catch (_) {}
    }
    return const [];
  }

  String _categoryQuery(String category) => switch (category) {
        'Sinhala' => 'new sinhala songs 2026',
        'Hindi' => 'latest hindi bollywood songs 2026',
        'Tamil' => 'new tamil hit songs 2026',
        'English' => 'new english pop songs 2026',
        'Rap/EDM' => 'trending rap edm songs 2026',
        'Acoustic' => 'sinhala acoustic unplugged songs',
        _ => 'top songs sri lanka 2026',
      };

  Future<List<MishraaTrack>> searchSongs(
    String query, {
    int limit = 20,
    String apiKey = '',
  }) async {
    final clean = query.trim();
    if (clean.isEmpty) return const [];

    // 1. Native Android NewPipeExtractor YouTube Music "music_songs" filter (Official studio songs ONLY!)
    final npSongs = await _searchViaNewPipeMusic(clean, limit: limit);
    if (npSongs.isNotEmpty) return npSongs;

    // 2. Direct YouTube Music WEB_REMIX "Songs" filter (square album art, zero videos!)
    final ytmSongs = await _searchViaYtMusicWebRemix(clean, limit: limit);
    if (ytmSongs.isNotEmpty) return ytmSongs;

    // 3. Official-Audio filtered fallback (strictly excludes TV clips, news, shorts, vlogs, fan junk)
    final key = apiKey.trim();
    if (key.isNotEmpty) {
      try {
        final official = await _searchOfficialApi('$clean official audio', key, limit: limit + 8);
        final ranked = _filterAndRankSongsOnly(official, limit: limit);
        if (ranked.isNotEmpty) return ranked;
      } catch (_) {
        // Fall through to youtube_explode_dart
      }
    }

    final results = await _yt.search.search('$clean official audio topic');
    final rawTracks = <MishraaTrack>[];
    for (final v in results) {
      final vid = v.id.value;
      rawTracks.add(
        MishraaTrack(
          id: 'ytm_$vid',
          title: v.title,
          artist: v.author,
          album: 'YouTube Music',
          genre: 'Song',
          source: 'ytmusic',
          streamRef: vid,
          artworkUrl: v.thumbnails.highResUrl,
          durationSec: v.duration?.inSeconds ?? 0,
          downloadable: true,
        ),
      );
      if (rawTracks.length >= limit + 15) break;
    }
    return _filterAndRankSongsOnly(rawTracks, limit: limit);
  }

  final Map<String, ({ResolvedAudioStream stream, DateTime expiresAt})> _streamCache = {};

  static bool isValidStreamUri(String raw) {
    if (raw.trim().isEmpty) return false;
    final uri = Uri.tryParse(raw.trim());
    return uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.hasAuthority &&
        uri.host.isNotEmpty;
  }

  Future<bool> _probeStream(String url, Map<String, String> headers) async {
    if (!isValidStreamUri(url)) return false;
    try {
      final req = http.Request('GET', Uri.parse(url));
      req.headers.addAll(headers);
      req.headers['Range'] = 'bytes=0-1023';
      final client = http.Client();
      try {
        final streamed = await client.send(req).timeout(const Duration(seconds: 7));
        // Drain/abort body immediately so we don't keep the socket open
        final ok = streamed.statusCode == 200 || streamed.statusCode == 206;
        return ok;
      } finally {
        client.close();
      }
    } catch (_) {
      return false;
    }
  }

  Future<ResolvedAudioStream?> _resolveViaInnerTube(String videoId) async {
    final clients = [
      (
        name: 'ANDROID_SDKLESS',
        url: 'https://www.youtube.com/youtubei/v1/player?prettyPrint=false',
        ua: 'com.google.android.youtube/20.10.38 (Linux; U; Android 11) gzip',
        payload: {
          'context': {
            'client': {
              'clientName': 'ANDROID',
              'clientVersion': '20.10.38',
              'userAgent': 'com.google.android.youtube/20.10.38 (Linux; U; Android 11) gzip',
              'hl': 'en',
              'gl': 'LK',
              'timeZone': 'UTC',
              'utcOffsetMinutes': 0,
              'osName': 'Android',
              'osVersion': '11',
            },
          },
          'videoId': videoId,
          'contentCheckOk': true,
          'racyCheckOk': true,
        },
      ),
      (
        name: 'IOS',
        url: YoutubeApiClient.ios.apiUrl,
        ua: 'com.google.ios.youtube/20.10.4 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)',
        payload: {
          'context': {
            'client': {
              'clientName': 'IOS',
              'clientVersion': '20.10.4',
              'deviceMake': 'Apple',
              'deviceModel': 'iPhone16,2',
              'userAgent': 'com.google.ios.youtube/20.10.4 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)',
              'hl': 'en',
              'platform': 'MOBILE',
              'osName': 'IOS',
              'osVersion': '18.1.0.22B83',
              'timeZone': 'UTC',
              'gl': 'LK',
              'utcOffsetMinutes': 0,
            },
          },
          'videoId': videoId,
          'contentCheckOk': true,
          'racyCheckOk': true,
        },
      ),
      (
        name: 'ANDROID_VR',
        url: 'https://www.youtube.com/youtubei/v1/player?prettyPrint=false',
        ua: 'com.google.android.apps.youtube.vr.oculus/1.56.21 (Linux; U; Android 12) gzip',
        payload: {
          'context': {
            'client': {
              'clientName': 'ANDROID_VR',
              'clientVersion': '1.56.21',
              'deviceModel': 'Quest 3',
              'osVersion': '12',
              'osName': 'Android',
              'androidSdkVersion': '32',
              'hl': 'en',
              'gl': 'LK',
              'timeZone': 'UTC',
              'utcOffsetMinutes': 0,
            },
          },
          'videoId': videoId,
          'contentCheckOk': true,
          'racyCheckOk': true,
        },
      ),
      (
        name: 'ANDROID',
        url: 'https://www.youtube.com/youtubei/v1/player?prettyPrint=false',
        ua: 'com.google.android.youtube/20.10.38 (Linux; U; Android 11) gzip',
        payload: {
          'context': {
            'client': {
              'clientName': 'ANDROID',
              'clientVersion': '20.10.38',
              'androidSdkVersion': 30,
              'userAgent': 'com.google.android.youtube/20.10.38 (Linux; U; Android 11) gzip',
              'hl': 'en',
              'gl': 'LK',
              'timeZone': 'UTC',
              'utcOffsetMinutes': 0,
              'osName': 'Android',
              'osVersion': '11',
            },
          },
          'videoId': videoId,
          'contentCheckOk': true,
          'racyCheckOk': true,
        },
      ),
    ];

    for (final c in clients) {
      try {
        final resp = await http
            .post(
              Uri.parse(c.url),
              headers: {
                'Content-Type': 'application/json',
                'User-Agent': c.ua,
              },
              body: jsonEncode(c.payload),
            )
            .timeout(const Duration(seconds: 9));
        if (resp.statusCode != 200) continue;
        final obj = jsonDecode(resp.body) as Map<String, dynamic>;
        final adaptive = (obj['streamingData']?['adaptiveFormats'] as List?) ?? const [];
        final audioFormats = adaptive
            .whereType<Map<String, dynamic>>()
            .where((f) {
              final mime = (f['mimeType'] ?? '').toString();
              final url = (f['url'] ?? '').toString();
              return mime.startsWith('audio/') && isValidStreamUri(url);
            })
            .toList();
        if (audioFormats.isEmpty) continue;

        audioFormats.sort((a, b) {
          final aMp4 = (a['mimeType'] ?? '').toString().contains('mp4') ? 1 : 0;
          final bMp4 = (b['mimeType'] ?? '').toString().contains('mp4') ? 1 : 0;
          if (aMp4 != bMp4) return bMp4.compareTo(aMp4);
          final aBps = (a['bitrate'] as num?)?.toInt() ?? 0;
          final bBps = (b['bitrate'] as num?)?.toInt() ?? 0;
          return bBps.compareTo(aBps);
        });

        final headers = {'User-Agent': c.ua};
        for (final f in audioFormats.take(2)) {
          final url = f['url'].toString();
          final len = int.tryParse((f['contentLength'] ?? '0').toString()) ?? 0;
          if (await _probeStream(url, headers)) {
            return ResolvedAudioStream(url: url, headers: headers, totalBytes: len);
          }
        }
      } catch (_) {
        // Try next InnerTube client
      }
    }
    return null;
  }

  static const MethodChannel _newPipeChannel = MethodChannel('com.mishraa.app/newpipe');

  Future<ResolvedAudioStream?> _resolveViaNewPipe(String videoId) async {
    try {
      final raw = await _newPipeChannel.invokeMethod<Map<dynamic, dynamic>>(
        'getAudioStream',
        {'videoId': videoId},
      );
      if (raw == null) return null;
      final url = (raw['url'] ?? '').toString();
      if (!isValidStreamUri(url)) return null;
      final rawHeaders = raw['headers'];
      final headers = <String, String>{};
      if (rawHeaders is Map) {
        rawHeaders.forEach((k, v) {
          if (k != null && v != null) headers[k.toString()] = v.toString();
        });
      }
      final isHls = raw['isHls'] == true;
      final durationSec = (raw['durationSec'] as num?)?.toInt() ?? 0;
      final mimeType = (raw['mimeType'] ?? 'audio/mp4').toString();
      return ResolvedAudioStream(
        url: url,
        headers: headers,
        totalBytes: 0,
        mimeType: mimeType,
        isHls: isHls,
        durationSec: durationSec,
      );
    } catch (_) {
      return null;
    }
  }

  Future<List<ResolvedAudioStream>> _resolveAllCandidates(String videoId) async {
    final out = <ResolvedAudioStream>[];
    final np = await _resolveViaNewPipe(videoId);
    if (np != null && !np.isHls) out.add(np);
    final direct = await _resolveViaInnerTube(videoId);
    if (direct != null && !direct.isHls) out.add(direct);
    final ytClientsToTry = [
      YoutubeApiClient.androidSdkless,
      YoutubeApiClient.ios,
      YoutubeApiClient.androidVr,
    ];
    for (final client in ytClientsToTry) {
      try {
        final manifest = await _yt.videos.streamsClient.getManifest(
          videoId,
          ytClients: [client],
          requireWatchPage: false,
        );
        final valid = manifest.audioOnly
            .where((s) => isValidStreamUri(s.url.toString()))
            .toList();
        if (valid.isEmpty) continue;
        final m4a = valid.where((s) => s.codec.mimeType.contains('mp4')).toList();
        final sorted = (m4a.isNotEmpty ? m4a : valid)
          ..sort((a, b) => b.bitrate.bitsPerSecond.compareTo(a.bitrate.bitsPerSecond));
        final chosen = sorted.first;
        final ua = client.payload['context']?['client']?['userAgent']?.toString();
        final headers = ua != null && ua.isNotEmpty ? {'User-Agent': ua} : const <String, String>{};
        final urlStr = chosen.url.toString();
        if (await _probeStream(urlStr, headers)) {
          out.add(
            ResolvedAudioStream(
              url: urlStr,
              headers: headers,
              totalBytes: chosen.size.totalBytes,
              mimeType: chosen.codec.mimeType,
            ),
          );
          break;
        }
      } catch (_) {}
    }
    return out;
  }

  Future<ResolvedAudioStream> resolveAudioStream(String videoId, {bool bypassCache = false}) async {
    if (!bypassCache) {
      final cached = _streamCache[videoId];
      if (cached != null && DateTime.now().isBefore(cached.expiresAt)) {
        return cached.stream;
      }
    }

    // 1. Native Android NewPipeExtractor v0.27.1 (only returns Range-probed 200/206 streams)
    final np = await _resolveViaNewPipe(videoId);
    if (np != null) {
      _streamCache[videoId] = (
        stream: np,
        expiresAt: DateTime.now().add(const Duration(minutes: 40)),
      );
      return np;
    }

    // 2. Direct InnerTube audio-only extraction (avoids youtube_explode_dart 3.1.0 HEAD bug on 4K video & empty TV URI)
    final direct = await _resolveViaInnerTube(videoId);
    if (direct != null) {
      _streamCache[videoId] = (
        stream: direct,
        expiresAt: DateTime.now().add(const Duration(minutes: 40)),
      );
      return direct;
    }

    // 3. Safe youtube_explode_dart fallback (never uses ciphered TV client)
    final ytClientsToTry = [
      YoutubeApiClient.androidSdkless,
      YoutubeApiClient.ios,
      YoutubeApiClient.androidVr,
    ];
    for (final client in ytClientsToTry) {
      try {
        final manifest = await _yt.videos.streamsClient.getManifest(
          videoId,
          ytClients: [client],
          requireWatchPage: false,
        );
        final valid = manifest.audioOnly
            .where((s) => isValidStreamUri(s.url.toString()))
            .toList();
        if (valid.isEmpty) continue;
        final m4a = valid.where((s) => s.codec.mimeType.contains('mp4')).toList();
        final sorted = (m4a.isNotEmpty ? m4a : valid)
          ..sort((a, b) => b.bitrate.bitsPerSecond.compareTo(a.bitrate.bitsPerSecond));
        final chosen = sorted.first;
        final ua = client.payload['context']?['client']?['userAgent']?.toString();
        final headers = ua != null && ua.isNotEmpty ? {'User-Agent': ua} : const <String, String>{};
        final urlStr = chosen.url.toString();
        if (await _probeStream(urlStr, headers)) {
          final resolved = ResolvedAudioStream(
            url: urlStr,
            headers: headers,
            totalBytes: chosen.size.totalBytes,
            mimeType: chosen.codec.mimeType,
          );
          _streamCache[videoId] = (
            stream: resolved,
            expiresAt: DateTime.now().add(const Duration(minutes: 40)),
          );
          return resolved;
        }
      } catch (_) {
        // Continue to next client
      }
    }

    throw Exception(
      'YouTube මෙම song එකට direct audio block කළා (403). වෙන Official Song version එකක් try කරන්න.',
    );
  }

  Future<String> getAudioStreamUrl(String videoId) async {
    final s = await resolveAudioStream(videoId);
    return s.url;
  }

  Future<File> downloadAudioFile({
    required String videoId,
    required File destination,
    required void Function(double progress) onProgress,
  }) async {
    final candidates = await _resolveAllCandidates(videoId);
    if (candidates.isEmpty) {
      throw Exception('මෙම song එකට playable audio stream එකක් හමුවුණේ නැහැ (403/Restricted).');
    }

    Exception? lastError;
    for (final resolved in candidates) {
      final totalBytes = resolved.totalBytes;
      final tmp = File('${destination.path}.part');
      if (await tmp.exists()) await tmp.delete();
      final client = http.Client();
      final sink = tmp.openWrite();
      var received = 0;
      try {
        final req = http.Request('GET', Uri.parse(resolved.url));
        req.headers.addAll(resolved.headers);
        req.headers['Range'] = 'bytes=0-';
        final resp = await client.send(req).timeout(const Duration(seconds: 20));
        if (resp.statusCode != 200 && resp.statusCode != 206) {
          lastError = Exception('Audio download rejected (HTTP ${resp.statusCode}).');
          continue;
        }
        final effectiveTotal = totalBytes > 0 ? totalBytes : (resp.contentLength ?? 0);
        await for (final chunk in resp.stream) {
          sink.add(chunk);
          received += chunk.length;
          if (effectiveTotal > 0) {
            onProgress((received / effectiveTotal).clamp(0.0, 1.0));
          }
        }
        await sink.flush();
        await sink.close();
        client.close();
        if (received < 10000) {
          lastError = Exception('Incomplete audio stream received.');
          continue;
        }
        if (await destination.exists()) await destination.delete();
        await tmp.rename(destination.path);
        _streamCache[videoId] = (
          stream: resolved,
          expiresAt: DateTime.now().add(const Duration(minutes: 40)),
        );
        onProgress(1.0);
        return destination;
      } catch (e) {
        lastError = Exception(e.toString().replaceFirst('Exception: ', ''));
        try {
          await sink.close();
        } catch (_) {}
        client.close();
      }
    }

    throw lastError ?? Exception('Audio download failed (HTTP 403).');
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
