import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models.dart';

/// Lightweight Firebase Auth + Cloud Firestore REST client targeting ms-dev-os-2026.
class FirebaseService {
  static const _fsBase =
      'https://firestore.googleapis.com/v1/projects/${AppConstants.firebaseProjectId}/databases/(default)/documents';

  String _friendlyError(String msg) {
    if (msg.contains('EMAIL_EXISTS')) return 'මේ email එක දැනටමත් register වෙලා! Sign In tab එකට යන්න.';
    if (msg.contains('INVALID_LOGIN_CREDENTIALS') || msg.contains('INVALID_PASSWORD') || msg.contains('EMAIL_NOT_FOUND')) {
      return 'Email හෝ Password වැරදියි. නැවත check කරන්න.';
    }
    if (msg.contains('WEAK_PASSWORD')) return 'Password එක අඩුම අකුරු 6ක් දාන්න.';
    if (msg.contains('OPERATION_NOT_ALLOWED')) {
      return 'Firebase Console → Authentication → Email/Password Enable කරන්න.';
    }
    return msg;
  }

  Future<UserSession> signIn(String email, String password) async {
    final uri = Uri.parse(
      'https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=${AppConstants.firebaseApiKey}',
    );
    final resp = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email.trim(), 'password': password, 'returnSecureToken': true}),
    );
    final obj = jsonDecode(resp.body) as Map<String, dynamic>;
    if (resp.statusCode != 200) {
      throw Exception(_friendlyError(obj['error']?['message']?.toString() ?? 'Login error'));
    }
    return UserSession(
      uid: obj['localId'].toString(),
      email: (obj['email'] ?? email.trim()).toString(),
      displayName: (obj['displayName']?.toString().isNotEmpty == true)
          ? obj['displayName'].toString()
          : email.split('@').first,
      idToken: obj['idToken'].toString(),
      refreshToken: obj['refreshToken'].toString(),
    );
  }

  Future<UserSession> signUp(String name, String email, String password) async {
    final uri = Uri.parse(
      'https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=${AppConstants.firebaseApiKey}',
    );
    final resp = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email.trim(), 'password': password, 'returnSecureToken': true}),
    );
    final obj = jsonDecode(resp.body) as Map<String, dynamic>;
    if (resp.statusCode != 200) {
      throw Exception(_friendlyError(obj['error']?['message']?.toString() ?? 'Sign-up error'));
    }
    final session = UserSession(
      uid: obj['localId'].toString(),
      email: (obj['email'] ?? email.trim()).toString(),
      displayName: name.trim().isNotEmpty ? name.trim() : email.split('@').first,
      idToken: obj['idToken'].toString(),
      refreshToken: obj['refreshToken'].toString(),
    );
    try {
      await http.post(
        Uri.parse('https://identitytoolkit.googleapis.com/v1/accounts:update?key=${AppConstants.firebaseApiKey}'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'idToken': session.idToken, 'displayName': session.displayName, 'returnSecureToken': false}),
      );
      await saveUserProfile(session, AppThemeOption.crimson.key);
    } catch (_) {}
    return session;
  }

  Future<void> resetPassword(String email) async {
    final uri = Uri.parse(
      'https://identitytoolkit.googleapis.com/v1/accounts:sendOobCode?key=${AppConstants.firebaseApiKey}',
    );
    final resp = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'requestType': 'PASSWORD_RESET', 'email': email.trim()}),
    );
    if (resp.statusCode != 200) {
      final obj = jsonDecode(resp.body) as Map<String, dynamic>;
      throw Exception(_friendlyError(obj['error']?['message']?.toString() ?? 'Error'));
    }
  }

  Future<UserSession?> refreshSession(UserSession old) async {
    try {
      final resp = await http.post(
        Uri.parse('https://securetoken.googleapis.com/v1/token?key=${AppConstants.firebaseApiKey}'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: 'grant_type=refresh_token&refresh_token=${Uri.encodeComponent(old.refreshToken)}',
      );
      if (resp.statusCode != 200) return null;
      final obj = jsonDecode(resp.body) as Map<String, dynamic>;
      return UserSession(
        uid: old.uid,
        email: old.email,
        displayName: old.displayName,
        idToken: obj['id_token'].toString(),
        refreshToken: (obj['refresh_token'] ?? old.refreshToken).toString(),
      );
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> _sv(String v) => {'stringValue': v};
  Map<String, dynamic> _iv(int v) => {'integerValue': '$v'};
  Map<String, dynamic> _bv(bool v) => {'booleanValue': v};

  String _safeId(String id) => id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');

  Future<void> saveUserProfile(UserSession s, String themeKey) async {
    await http.patch(
      Uri.parse('$_fsBase/mishraa_users/${s.uid}'),
      headers: {'Authorization': 'Bearer ${s.idToken}', 'Content-Type': 'application/json'},
      body: jsonEncode({
        'fields': {
          'displayName': _sv(s.displayName.length > 80 ? s.displayName.substring(0, 80) : s.displayName),
          'email': _sv(s.email),
          'theme': _sv(themeKey),
          'updatedAt': _sv(DateTime.now().toUtc().toIso8601String()),
        }
      }),
    );
  }

  Future<String?> fetchUserTheme(UserSession s) async {
    try {
      final resp = await http.get(
        Uri.parse('$_fsBase/mishraa_users/${s.uid}'),
        headers: {'Authorization': 'Bearer ${s.idToken}'},
      );
      if (resp.statusCode != 200) return null;
      final obj = jsonDecode(resp.body) as Map<String, dynamic>;
      return obj['fields']?['theme']?['stringValue']?.toString();
    } catch (_) {
      return null;
    }
  }

  Future<void> saveLikedTrack(UserSession s, MishraaTrack t) async {
    final docId = _safeId(t.id);
    await http.patch(
      Uri.parse('$_fsBase/mishraa_users/${s.uid}/liked/$docId'),
      headers: {'Authorization': 'Bearer ${s.idToken}', 'Content-Type': 'application/json'},
      body: jsonEncode({
        'fields': {
          'id': _sv(t.id),
          'title': _sv(t.title.length > 200 ? t.title.substring(0, 200) : t.title),
          'artist': _sv(t.artist.length > 200 ? t.artist.substring(0, 200) : t.artist),
          'album': _sv(t.album),
          'genre': _sv(t.genre),
          'source': _sv(t.source),
          'streamUrl': _sv(t.streamRef),
          'artworkUrl': _sv(t.artworkUrl),
          'duration': _iv(t.durationSec.clamp(0, 36000)),
          'downloadable': _bv(t.downloadable),
          'likedAt': _sv(DateTime.now().toUtc().toIso8601String()),
        }
      }),
    );
  }

  Future<void> removeLikedTrack(UserSession s, String trackId) async {
    await http.delete(
      Uri.parse('$_fsBase/mishraa_users/${s.uid}/liked/${_safeId(trackId)}'),
      headers: {'Authorization': 'Bearer ${s.idToken}'},
    );
  }

  Future<List<MishraaTrack>> fetchLikedTracks(UserSession s) async {
    try {
      final resp = await http.get(
        Uri.parse('$_fsBase/mishraa_users/${s.uid}/liked?pageSize=200'),
        headers: {'Authorization': 'Bearer ${s.idToken}'},
      );
      if (resp.statusCode != 200) return const [];
      final docs = (jsonDecode(resp.body)['documents'] as List?) ?? const [];
      return docs.map((d) {
        final f = (d['fields'] as Map<String, dynamic>?) ?? {};
        return MishraaTrack(
          id: (f['id']?['stringValue'] ?? '').toString(),
          title: (f['title']?['stringValue'] ?? 'Track').toString(),
          artist: (f['artist']?['stringValue'] ?? '').toString(),
          album: (f['album']?['stringValue'] ?? '').toString(),
          genre: (f['genre']?['stringValue'] ?? '').toString(),
          source: (f['source']?['stringValue'] ?? 'ytmusic').toString(),
          streamRef: (f['streamUrl']?['stringValue'] ?? '').toString(),
          artworkUrl: (f['artworkUrl']?['stringValue'] ?? '').toString(),
          durationSec: int.tryParse((f['duration']?['integerValue'] ?? '0').toString()) ?? 0,
          downloadable: f['downloadable']?['booleanValue'] != false,
        );
      }).where((t) => t.id.isNotEmpty && t.streamRef.isNotEmpty).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> savePlaylist(UserSession s, MishraaPlaylist p) async {
    final docId = _safeId(p.id);
    await http.patch(
      Uri.parse('$_fsBase/mishraa_users/${s.uid}/playlists/$docId'),
      headers: {'Authorization': 'Bearer ${s.idToken}', 'Content-Type': 'application/json'},
      body: jsonEncode({
        'fields': {
          'id': _sv(docId),
          'name': _sv(p.name),
          'description': _sv(p.description),
          'trackIds': {
            'arrayValue': {
              'values': p.trackIds.take(500).map((id) => _sv(id)).toList(),
            }
          },
          'colorHex': _sv(p.colorHex),
          'updatedAt': _sv(DateTime.now().toUtc().toIso8601String()),
        }
      }),
    );
  }

  Future<void> deletePlaylist(UserSession s, String id) async {
    await http.delete(
      Uri.parse('$_fsBase/mishraa_users/${s.uid}/playlists/${_safeId(id)}'),
      headers: {'Authorization': 'Bearer ${s.idToken}'},
    );
  }

  Future<List<MishraaPlaylist>> fetchPlaylists(UserSession s) async {
    try {
      final resp = await http.get(
        Uri.parse('$_fsBase/mishraa_users/${s.uid}/playlists?pageSize=200'),
        headers: {'Authorization': 'Bearer ${s.idToken}'},
      );
      if (resp.statusCode != 200) return const [];
      final docs = (jsonDecode(resp.body)['documents'] as List?) ?? const [];
      return docs.map((d) {
        final f = (d['fields'] as Map<String, dynamic>?) ?? {};
        final arr = (f['trackIds']?['arrayValue']?['values'] as List?) ?? const [];
        return MishraaPlaylist(
          id: (f['id']?['stringValue'] ?? '').toString(),
          name: (f['name']?['stringValue'] ?? 'Playlist').toString(),
          description: (f['description']?['stringValue'] ?? '').toString(),
          trackIds: arr.map((e) => (e['stringValue'] ?? '').toString()).where((e) => e.isNotEmpty).toList(),
          colorHex: (f['colorHex']?['stringValue'] ?? '#FF2E63').toString(),
        );
      }).toList();
    } catch (_) {
      return const [];
    }
  }
}
