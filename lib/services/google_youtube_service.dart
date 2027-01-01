import 'dart:convert';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import '../models.dart';

class YouTubeLibraryPlaylist {
  const YouTubeLibraryPlaylist({
    required this.id,
    required this.title,
    required this.itemCount,
    required this.tracks,
  });

  final String id;
  final String title;
  final int itemCount;
  final List<MishraaTrack> tracks;
}

class YouTubeSuspendedException implements Exception {
  const YouTubeSuspendedException(this.message);
  final String message;
  @override
  String toString() => message;
}

class YouTubeSyncResult {
  const YouTubeSyncResult({
    required this.accountEmail,
    required this.accountName,
    required this.likedTracks,
    required this.playlists,
    this.idToken = '',
    this.photoUrl = '',
    this.syncWarning = '',
  });

  final String accountEmail;
  final String accountName;
  final List<MishraaTrack> likedTracks;
  final List<YouTubeLibraryPlaylist> playlists;
  final String idToken;
  final String photoUrl;
  final String syncWarning;
}

/// Official Google OAuth (youtube.readonly) integration to verify active YouTube status,
/// link a Firebase account, and sync liked videos & playlists per user.
class GoogleYouTubeService {
  static const List<String> _scopes = ['https://www.googleapis.com/auth/youtube.readonly'];
  static const String _ytApiBase = 'https://www.googleapis.com/youtube/v3';

  bool _initialized = false;
  GoogleSignInAccount? _account;

  GoogleSignInAccount? get currentAccount => _account;

  Future<void> _ensureInit() async {
    if (_initialized) return;
    await GoogleSignIn.instance.initialize(
      serverClientId: AppConstants.googleWebClientId,
    );
    _initialized = true;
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

  String _unescape(String s) => s
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>');

  int _parseIsoDuration(String iso) {
    final m = RegExp(r'^PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?$').firstMatch(iso);
    if (m == null) return 0;
    final h = int.tryParse(m.group(1) ?? '0') ?? 0;
    final min = int.tryParse(m.group(2) ?? '0') ?? 0;
    final sec = int.tryParse(m.group(3) ?? '0') ?? 0;
    return h * 3600 + min * 60 + sec;
  }

  bool _isSuspendedApiError(int statusCode, String body) {
    if (statusCode != 401 && statusCode != 403) return false;
    try {
      final obj = jsonDecode(body);
      final err = obj is Map ? obj['error'] : null;
      if (err is! Map) return false;
      final msg = (err['message'] ?? '').toString().toLowerCase();
      final errors = (err['errors'] as List?) ?? const [];
      for (final e in errors) {
        if (e is! Map) continue;
        final reason = (e['reason'] ?? '').toString();
        if (reason == 'accountSuspended' ||
            reason == 'channelSuspended' ||
            reason == 'channelClosed' ||
            reason == 'userForbidden') {
          return true;
        }
      }
      if (msg.contains('suspended') || msg.contains('terminated') || msg.contains('banned')) {
        return true;
      }
    } catch (_) {}
    return false;
  }

  static bool isSuspendedResponse(int statusCode, String body) {
    return GoogleYouTubeService()._isSuspendedApiError(statusCode, body);
  }

  Future<YouTubeSyncResult> signInAndSync() async {
    await _ensureInit();
    final account = await GoogleSignIn.instance.authenticate(scopeHint: _scopes);
    _account = account;
    return _fetchLibrary(account);
  }

  Future<YouTubeSyncResult?> trySilentSignInAndSync() async {
    try {
      await _ensureInit();
      final future = GoogleSignIn.instance.attemptLightweightAuthentication();
      final account = future != null ? await future : null;
      if (account == null) return null;
      _account = account;
      return await _fetchLibrary(account);
    } on YouTubeSuspendedException {
      rethrow;
    } catch (_) {
      return null;
    }
  }

  Future<YouTubeSyncResult> syncExisting() async {
    await _ensureInit();
    final account = _account;
    if (account == null) {
      return signInAndSync();
    }
    return _fetchLibrary(account);
  }

  Future<void> signOut() async {
    await _ensureInit();
    _account = null;
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }

  Future<void> disconnect() async {
    await _ensureInit();
    _account = null;
    try {
      await GoogleSignIn.instance.disconnect();
    } catch (_) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
  }

  Future<YouTubeSyncResult> _fetchLibrary(GoogleSignInAccount account) async {
    final idToken = account.authentication.idToken ?? '';
    final photoUrl = account.photoUrl ?? '';
    String warning = '';
    final liked = <MishraaTrack>[];
    final playlists = <YouTubeLibraryPlaylist>[];

    final authz = await account.authorizationClient.authorizeScopes(_scopes);
    final headers = {'Authorization': 'Bearer ${authz.accessToken}'};

    // 0. Check YouTube channel status — block ONLY suspended/terminated YouTube accounts.
    try {
      final chResp = await http
          .get(
            Uri.parse('$_ytApiBase/channels?part=id,status&mine=true'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 10));
      if (_isSuspendedApiError(chResp.statusCode, chResp.body)) {
        await disconnect();
        throw const YouTubeSuspendedException(
          'මෙම Google/YouTube account එක suspended කරලා තියෙනවා. වෙන active Google account එකකින් log වෙන්න.',
        );
      }
    } on YouTubeSuspendedException {
      rethrow;
    } catch (_) {
      // Network hiccup during channel check — continue gracefully
    }

    // 1. Liked Videos
    final likedResp = await http
        .get(
          Uri.parse('$_ytApiBase/videos?part=snippet,contentDetails&myRating=like&maxResults=25'),
          headers: headers,
        )
        .timeout(const Duration(seconds: 12));
    if (likedResp.statusCode == 200) {
      final items = (jsonDecode(likedResp.body)['items'] as List?) ?? const [];
      for (final raw in items) {
        if (raw is! Map) continue;
        final item = Map<String, dynamic>.from(raw);
        final vid = (item['id'] ?? '').toString();
        if (vid.isEmpty) continue;
        final snip = item['snippet'] is Map ? Map<String, dynamic>.from(item['snippet'] as Map) : <String, dynamic>{};
        final cd = item['contentDetails'] is Map ? Map<String, dynamic>.from(item['contentDetails'] as Map) : <String, dynamic>{};
        liked.add(
          MishraaTrack(
            id: 'ytm_$vid',
            title: _unescape((snip['title'] ?? 'Untitled').toString()),
            artist: _unescape((snip['channelTitle'] ?? 'YouTube').toString()),
            album: 'YouTube Liked',
            genre: 'YouTube',
            source: 'ytmusic',
            streamRef: vid,
            artworkUrl: _pickThumb(
              snip['thumbnails'] is Map ? Map<String, dynamic>.from(snip['thumbnails'] as Map) : null,
              vid,
            ),
            durationSec: _parseIsoDuration((cd['duration'] ?? '').toString()),
            downloadable: true,
          ),
        );
      }
    } else if (_isSuspendedApiError(likedResp.statusCode, likedResp.body)) {
      await disconnect();
      throw const YouTubeSuspendedException(
        'මෙම Google/YouTube account එක suspended කරලා තියෙනවා. වෙන active Google account එකකින් log වෙන්න.',
      );
    } else if (likedResp.statusCode == 403 || likedResp.statusCode == 401) {
      // Do NOT block non-suspended Google accounts (e.g. no YT channel yet or API quota/setup note)
      warning = _extractApiError(likedResp.body);
    }

    // 2. User Playlists (first 8 playlists, up to 25 items each)
    final plResp = await http
        .get(
          Uri.parse('$_ytApiBase/playlists?part=snippet,contentDetails&mine=true&maxResults=8'),
          headers: headers,
        )
        .timeout(const Duration(seconds: 12));
    if (plResp.statusCode == 200) {
      final plItems = (jsonDecode(plResp.body)['items'] as List?) ?? const [];
      for (final rawPl in plItems) {
        if (rawPl is! Map) continue;
        final pl = Map<String, dynamic>.from(rawPl);
        final plId = (pl['id'] ?? '').toString();
        if (plId.isEmpty) continue;
        final snip = pl['snippet'] is Map ? Map<String, dynamic>.from(pl['snippet'] as Map) : <String, dynamic>{};
        final cd = pl['contentDetails'] is Map ? Map<String, dynamic>.from(pl['contentDetails'] as Map) : <String, dynamic>{};
        final tracks = await _fetchPlaylistTracks(plId, headers);
        playlists.add(
          YouTubeLibraryPlaylist(
            id: plId,
            title: _unescape((snip['title'] ?? 'Playlist').toString()),
            itemCount: (cd['itemCount'] as num?)?.toInt() ?? tracks.length,
            tracks: tracks,
          ),
        );
      }
    } else if (_isSuspendedApiError(plResp.statusCode, plResp.body)) {
      await disconnect();
      throw const YouTubeSuspendedException(
        'මෙම Google/YouTube account එක suspended කරලා තියෙනවා. වෙන active Google account එකකින් log වෙන්න.',
      );
    }

    return YouTubeSyncResult(
      accountEmail: account.email,
      accountName: account.displayName ?? account.email.split('@').first,
      likedTracks: liked,
      playlists: playlists,
      idToken: idToken,
      photoUrl: photoUrl,
      syncWarning: warning,
    );
  }

  Future<List<MishraaTrack>> _fetchPlaylistTracks(String playlistId, Map<String, String> headers) async {
    final out = <MishraaTrack>[];
    try {
      final resp = await http
          .get(
            Uri.parse('$_ytApiBase/playlistItems?part=snippet,contentDetails&playlistId=$playlistId&maxResults=25'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return out;
      final items = (jsonDecode(resp.body)['items'] as List?) ?? const [];
      for (final raw in items) {
        if (raw is! Map) continue;
        final item = Map<String, dynamic>.from(raw);
        final snip = item['snippet'] is Map ? Map<String, dynamic>.from(item['snippet'] as Map) : <String, dynamic>{};
        final resId = snip['resourceId'] is Map ? Map<String, dynamic>.from(snip['resourceId'] as Map) : <String, dynamic>{};
        final vid = (resId['videoId'] ?? '').toString();
        if (vid.isEmpty) continue;
        out.add(
          MishraaTrack(
            id: 'ytm_$vid',
            title: _unescape((snip['title'] ?? 'Untitled').toString()),
            artist: _unescape((snip['videoOwnerChannelTitle'] ?? snip['channelTitle'] ?? 'YouTube').toString()),
            album: 'YouTube Playlist',
            genre: 'YT Sync',
            source: 'ytmusic',
            streamRef: vid,
            artworkUrl: _pickThumb(
              snip['thumbnails'] is Map ? Map<String, dynamic>.from(snip['thumbnails'] as Map) : null,
              vid,
            ),
            durationSec: 0,
            downloadable: true,
          ),
        );
      }
    } catch (_) {
      // Skip playlist if private/unavailable
    }
    return out;
  }

  String _extractApiError(String body) {
    try {
      final obj = jsonDecode(body);
      return obj['error']?['message']?.toString() ?? 'Check OAuth Client ID & YouTube Data API v3';
    } catch (_) {
      return 'Check OAuth Client ID & YouTube Data API v3';
    }
  }
}
