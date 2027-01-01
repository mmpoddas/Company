import 'package:flutter/material.dart';

class AppConstants {
  static const String appName = 'Mishraa';
  static const String packageName = 'com.mishraa.app';
  static const String versionName = '3.1.0';
  static const int versionCode = 30100;

  // Public Firebase Web App client config for ms-dev-os-2026 (NOT a secret — enforced by firestore.rules)
  static const String firebaseProjectId = 'ms-dev-os-2026';
  static const String firebaseApiKey = 'AIzaSyBYsfpS8eqYZx9LnMVymVvPuE86gsQSOdY';

  // Public Google Web OAuth Client ID for ms-dev-os-2026 (required as serverClientId on Android google_sign_in v7)
  static const String googleWebClientId = '32421828996-64ksi7ms9m9a3s4tvka6nd26ui7p8ooc.apps.googleusercontent.com';

  // Canonical GitHub Auto-Updater targets
  static const String releasesApiUrl = 'https://api.github.com/repos/mmpoddas/Company/releases/latest';
  static const String versionJsonUrl = 'https://mmpoddas.github.io/Company/version.json';
}

enum AppThemeOption {
  crimson('crimson', 'Crimson Rose', Color(0xFFFF2E63), Color(0xFF9333EA)),
  emerald('emerald', 'Spotify Emerald', Color(0xFF1DB954), Color(0xFF059669)),
  purple('purple', 'Electric Purple', Color(0xFFA855F7), Color(0xFFEC4899)),
  cyan('cyan', 'Ocean Cyan', Color(0xFF06B6D4), Color(0xFF3B82F6));

  const AppThemeOption(this.key, this.label, this.primary, this.secondary);
  final String key;
  final String label;
  final Color primary;
  final Color secondary;

  LinearGradient get gradient => LinearGradient(
        colors: [primary, secondary],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  static AppThemeOption fromKey(String? key) {
    return AppThemeOption.values.firstWhere(
      (e) => e.key == key,
      orElse: () => AppThemeOption.crimson,
    );
  }
}

class MishraaTrack {
  const MishraaTrack({
    required this.id,
    required this.title,
    required this.artist,
    this.album = 'YouTube Music',
    this.genre = 'Music',
    this.source = 'ytmusic',
    required this.streamRef,
    this.artworkUrl = '',
    this.durationSec = 0,
    this.downloadable = true,
  });

  final String id;
  final String title;
  final String artist;
  final String album;
  final String genre;
  final String source; // 'ytmusic' | 'local' | 'custom'
  final String streamRef; // YouTube videoId for ytmusic, or local file path
  final String artworkUrl;
  final int durationSec;
  final bool downloadable;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'artist': artist,
        'album': album,
        'genre': genre,
        'source': source,
        'streamRef': streamRef,
        'artworkUrl': artworkUrl,
        'durationSec': durationSec,
        'downloadable': downloadable,
      };

  factory MishraaTrack.fromJson(Map<String, dynamic> j) => MishraaTrack(
        id: (j['id'] ?? '').toString(),
        title: (j['title'] ?? 'Untitled').toString(),
        artist: (j['artist'] ?? 'Unknown Artist').toString(),
        album: (j['album'] ?? '').toString(),
        genre: (j['genre'] ?? 'Music').toString(),
        source: (j['source'] ?? 'ytmusic').toString(),
        streamRef: (j['streamRef'] ?? j['streamUrl'] ?? '').toString(),
        artworkUrl: (j['artworkUrl'] ?? '').toString(),
        durationSec: (j['durationSec'] is int)
            ? j['durationSec'] as int
            : int.tryParse((j['durationSec'] ?? '0').toString()) ?? 0,
        downloadable: j['downloadable'] != false,
      );
}

class MishraaPlaylist {
  const MishraaPlaylist({
    required this.id,
    required this.name,
    this.description = '',
    this.trackIds = const [],
    this.colorHex = '#FF2E63',
  });

  final String id;
  final String name;
  final String description;
  final List<String> trackIds;
  final String colorHex;

  MishraaPlaylist copyWith({List<String>? trackIds}) => MishraaPlaylist(
        id: id,
        name: name,
        description: description,
        trackIds: trackIds ?? this.trackIds,
        colorHex: colorHex,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'trackIds': trackIds,
        'colorHex': colorHex,
      };

  factory MishraaPlaylist.fromJson(Map<String, dynamic> j) => MishraaPlaylist(
        id: (j['id'] ?? '').toString(),
        name: (j['name'] ?? 'Playlist').toString(),
        description: (j['description'] ?? '').toString(),
        trackIds: (j['trackIds'] is List)
            ? (j['trackIds'] as List).map((e) => e.toString()).toList()
            : const [],
        colorHex: (j['colorHex'] ?? '#FF2E63').toString(),
      );
}

class UserSession {
  const UserSession({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.idToken,
    required this.refreshToken,
    this.photoUrl = '',
    this.authProvider = 'password',
    this.googleLinked = false,
    this.googleEmail = '',
  });

  final String uid;
  final String email;
  final String displayName;
  final String idToken;
  final String refreshToken;
  final String photoUrl;
  final String authProvider; // 'google' | 'password'
  final bool googleLinked;
  final String googleEmail;

  UserSession copyWith({
    String? displayName,
    String? idToken,
    String? refreshToken,
    String? photoUrl,
    String? authProvider,
    bool? googleLinked,
    String? googleEmail,
  }) =>
      UserSession(
        uid: uid,
        email: email,
        displayName: displayName ?? this.displayName,
        idToken: idToken ?? this.idToken,
        refreshToken: refreshToken ?? this.refreshToken,
        photoUrl: photoUrl ?? this.photoUrl,
        authProvider: authProvider ?? this.authProvider,
        googleLinked: googleLinked ?? this.googleLinked,
        googleEmail: googleEmail ?? this.googleEmail,
      );
}

class UpdateInfo {
  const UpdateInfo({
    required this.versionCode,
    required this.versionName,
    required this.apkUrl,
    required this.notes,
    this.publishedAt = '',
  });

  final int versionCode;
  final String versionName;
  final String apkUrl;
  final String notes;
  final String publishedAt;
}
