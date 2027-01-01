import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'services/audius_service.dart';
import 'services/firebase_service.dart';
import 'services/google_youtube_service.dart';
import 'services/local_stream_proxy.dart';
import 'services/updater_service.dart';
import 'services/youtube_service.dart';

enum RepeatOption { off, all, one }

class MishraaController extends ChangeNotifier {
  MishraaController() {
    _init();
  }

  static const MethodChannel _mediaChannel = MethodChannel('com.mishraa.app/media');

  final MishraaYouTubeService ytService = MishraaYouTubeService();
  final AudiusService audius = AudiusService();
  final GoogleYouTubeService googleYt = GoogleYouTubeService();
  final FirebaseService firebase = FirebaseService();
  final UpdaterService updater = UpdaterService();
  final LocalStreamProxy streamProxy = LocalStreamProxy();
  final AudioPlayer mainPlayer = AudioPlayer();
  final AudioPlayer deckBPlayer = AudioPlayer();
  int _lastNotifSec = -1;
  double? streamCacheProgress;

  late SharedPreferences _prefs;
  final Map<String, MishraaTrack> _known = {};

  AppThemeOption theme = AppThemeOption.crimson;
  int selectedTab = 0; // 0 Home, 1 Search, 2 Library, 3 Profile
  bool showAuthScreen = true;
  bool needsGoogleLink = false;
  String googleLinkMessage = '';
  bool guestMode = false;
  UserSession? session;
  bool authBusy = false;
  String authMessage = '';
  String toast = '';
  Timer? _toastTimer;

  // Live Discovery & Search
  String selectedCategory = 'All';
  bool loadingHome = false;
  List<MishraaTrack> discoverTracks = [];
  List<MishraaTrack> audiusTracks = [];
  bool searching = false;
  String searchQuery = '';
  String searchSource = 'all'; // 'all', 'audius', 'yt'
  List<MishraaTrack> searchResults = [];

  // Library & Offline Downloads
  List<MishraaTrack> likedTracks = [];
  List<MishraaPlaylist> playlists = [];
  List<MishraaTrack> recentTracks = [];
  Set<String> downloadedIds = {};
  Map<String, double> downloadProgress = {};
  double offlineSizeMb = 0;

  // Google YouTube Account Sync (OAuth youtube.readonly)
  bool ytSyncBusy = false;
  String ytSyncedEmail = '';
  String ytSyncedName = '';
  String ytSyncStatus = '';
  bool ytSyncOk = false;
  List<MishraaTrack> ytSyncedLikes = [];
  List<YouTubeLibraryPlaylist> ytSyncedPlaylists = [];

  // Playback
  List<MishraaTrack> queue = [];
  MishraaTrack? currentTrack;
  bool isPlaying = false;
  bool buffering = false;
  bool officialEmbedActive = false;
  Duration position = Duration.zero;
  Duration duration = Duration.zero;
  bool shuffle = false;
  RepeatOption repeatMode = RepeatOption.off;
  double speed = 1.0;
  double volume = 1.0;
  int sleepMinutesLeft = 0;
  Timer? _sleepTimer;
  String lyricsText = '';
  bool lyricsLoading = false;

  // Smooth 60fps position updates without rebuilding whole app every frame
  final ValueNotifier<Duration> positionNotifier = ValueNotifier(Duration.zero);
  int _lastNotifyPosSec = -1;
  bool smartMixEnabled = false;
  bool _smartMixTriggeredForCurrent = false;
  String? _prefetchedNextId;
  bool _autoQueueBusy = false;
  Timer? _searchDebounce;

  // Artist Profile state
  bool artistLoading = false;
  String activeArtistName = '';
  List<MishraaTrack> artistTracks = [];

  // Dual-Deck DJ Mix Lab (powers Spotify-style Smart Auto-Mix!)
  MishraaTrack? deckATrack;
  MishraaTrack? deckBTrack;
  bool deckBPlaying = false;
  double crossfader = 0.0; // 0 = A, 1 = B
  bool autoMixRunning = false;
  Timer? _autoMixTimer;

  // Optional YouTube Data API v3 key (stored ONLY locally on device)
  String customApiBaseUrl = '';
  String customApiKey = '';
  String customApiStatus = '';
  bool customApiOk = false;
  bool testingApi = false;

  // GitHub Auto-Updater
  UpdateInfo? updateInfo;
  bool showUpdateDialog = false;
  bool checkingUpdate = false;
  bool updatingApk = false;
  double updateProgress = 0;
  String updateStatus = '';
  File? downloadedApk;

  Future<void> _init() async {
    _prefs = await SharedPreferences.getInstance();
    _restoreState();
    _wirePlayers();
    unawaited(refreshDiscover(selectedCategory));
    unawaited(checkForUpdate(silent: true));
    unawaited(_silentRefreshYouTubeSync());
  }

  void _pushMediaNotification({bool force = false}) {
    final t = currentTrack;
    if (t == null) return;
    final sec = position.inSeconds;
    if (!force && sec == _lastNotifSec) return;
    _lastNotifSec = sec;
    unawaited(
      _mediaChannel.invokeMethod('updateNowPlaying', {
        'title': t.title,
        'artist': t.artist,
        'artworkUrl': t.artworkUrl,
        'isPlaying': isPlaying,
        'buffering': buffering,
        'positionMs': position.inMilliseconds,
        'durationMs': duration.inMilliseconds,
      }).catchError((_) => null),
    );
  }

  void _wirePlayers() {
    _mediaChannel.setMethodCallHandler((call) async {
      if (call.method == 'onMediaAction') {
        final action = call.arguments?.toString() ?? '';
        switch (action) {
          case 'prev':
            await playPrev();
            break;
          case 'next':
            await playNext();
            break;
          case 'toggle':
            await togglePlayPause();
            break;
          case 'play':
            if (!mainPlayer.playing) await mainPlayer.play();
            break;
          case 'pause':
            if (mainPlayer.playing) await mainPlayer.pause();
            break;
        }
      } else if (call.method == 'onMediaSeek') {
        final ms = (call.arguments is num) ? (call.arguments as num).toInt() : 0;
        await seekTo(Duration(milliseconds: ms));
      }
    });

    mainPlayer.playingStream.listen((p) {
      isPlaying = p;
      _pushMediaNotification(force: true);
      notifyListeners();
    });
    mainPlayer.positionStream.listen((pos) {
      position = pos;
      positionNotifier.value = pos;
      _pushMediaNotification();

      // Spotify-style Smart Auto-Mix: smoothly crossfade 9s before track ends!
      if (smartMixEnabled &&
          isPlaying &&
          !autoMixRunning &&
          !_smartMixTriggeredForCurrent &&
          duration.inSeconds > 25 &&
          pos.inSeconds >= duration.inSeconds - 9) {
        _smartMixTriggeredForCurrent = true;
        unawaited(startSmartMixToNext());
      }

      if (pos.inSeconds != _lastNotifyPosSec) {
        _lastNotifyPosSec = pos.inSeconds;
        notifyListeners();
      }
    });
    mainPlayer.durationStream.listen((dur) {
      if (dur != null) {
        duration = dur;
        _pushMediaNotification(force: true);
        notifyListeners();
      }
    });
    mainPlayer.processingStateStream.listen((st) {
      buffering = st == ProcessingState.loading || st == ProcessingState.buffering;
      _pushMediaNotification(force: true);
      if (st == ProcessingState.completed) {
        if (repeatMode == RepeatOption.one) {
          mainPlayer.seek(Duration.zero);
          mainPlayer.play();
        } else {
          playNext();
        }
      }
      notifyListeners();
    });
    deckBPlayer.playingStream.listen((p) {
      deckBPlaying = p;
      notifyListeners();
    });
  }

  // ---- Strict Per-User Storage Scoping ----
  String _ukey(String base, [String? uidOverride]) {
    final uid = uidOverride ?? session?.uid ?? '';
    if (uid.isEmpty) return '';
    final safe = uid.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return 'u_${safe}_$base';
  }

  void _clearInMemoryUserData({bool stopAudio = true}) {
    _autoMixTimer?.cancel();
    autoMixRunning = false;
    _smartMixTriggeredForCurrent = false;
    _prefetchedNextId = null;
    if (stopAudio) {
      unawaited(mainPlayer.stop().catchError((_) => null));
      unawaited(deckBPlayer.stop().catchError((_) => null));
      unawaited(_mediaChannel.invokeMethod('dismiss').catchError((_) => null));
    }
    _known.clear();
    likedTracks = [];
    recentTracks = [];
    playlists = [];
    ytSyncedEmail = '';
    ytSyncedName = '';
    ytSyncedLikes = [];
    ytSyncedPlaylists = [];
    ytSyncOk = false;
    ytSyncStatus = '';
    ytSyncBusy = false;
    queue = [];
    currentTrack = null;
    deckATrack = null;
    deckBTrack = null;
    deckBPlaying = false;
    isPlaying = false;
    buffering = false;
    streamCacheProgress = null;
    position = Duration.zero;
    positionNotifier.value = Duration.zero;
    duration = Duration.zero;
    lyricsText = '';
    lyricsLoading = false;
    downloadedIds = {};
    downloadProgress = {};
    offlineSizeMb = 0;
    searchQuery = '';
    searchResults = [];
    activeArtistName = '';
    artistTracks = [];
    smartMixEnabled = false;
    theme = AppThemeOption.crimson;
    selectedTab = 0;
  }

  void _restoreUserScopedData(String uid) {
    theme = AppThemeOption.fromKey(_prefs.getString(_ukey('theme', uid)));
    likedTracks = _loadTracks(_ukey('liked_tracks', uid));
    recentTracks = _loadTracks(_ukey('recent_tracks', uid));
    playlists = _loadPlaylists(_ukey('playlists', uid));
    _restoreYouTubeSync(uid);

    for (final t in [...likedTracks, ...recentTracks, ...ytSyncedLikes]) {
      _known[t.id] = t;
    }
    for (final pl in ytSyncedPlaylists) {
      for (final t in pl.tracks) {
        _known[t.id] = t;
      }
    }
    unawaited(_refreshOfflineCache());
  }

  void _restoreState() {
    final uid = _prefs.getString('auth_uid');
    final email = _prefs.getString('auth_email');
    final name = _prefs.getString('auth_name');
    final idTok = _prefs.getString('auth_id_token');
    final refTok = _prefs.getString('auth_refresh_token');
    final photoUrl = _prefs.getString('auth_photo_url') ?? '';
    final provider = _prefs.getString('auth_provider') ?? 'password';
    final googleLinkedStored = _prefs.getBool('auth_google_linked') ?? false;
    final googleEmailStored = _prefs.getString('auth_google_email') ?? '';

    _clearInMemoryUserData(stopAudio: false);
    guestMode = false;

    if (uid != null && uid.isNotEmpty && email != null && idTok != null && refTok != null) {
      final userScopedLinked = _prefs.getBool(_ukey('google_linked', uid)) ?? false;
      final effectiveLinked = provider == 'google' || googleLinkedStored || userScopedLinked;
      final effectiveGoogleEmail = googleEmailStored.isNotEmpty
          ? googleEmailStored
          : (_prefs.getString(_ukey('google_email', uid)) ?? '');

      session = UserSession(
        uid: uid,
        email: email,
        displayName: (name != null && name.isNotEmpty) ? name : email.split('@').first,
        idToken: idTok,
        refreshToken: refTok,
        photoUrl: photoUrl,
        authProvider: provider,
        googleLinked: effectiveLinked,
        googleEmail: effectiveGoogleEmail,
      );
      showAuthScreen = false;
      needsGoogleLink = !effectiveLinked;
      _restoreUserScopedData(uid);
      unawaited(_syncFromCloud(session!));
    } else {
      session = null;
      showAuthScreen = true;
      needsGoogleLink = false;
    }

    customApiBaseUrl = '';
    customApiKey = '';
    notifyListeners();
  }

  void _saveYouTubeSync([String? uidOverride]) {
    final uid = uidOverride ?? session?.uid ?? '';
    if (uid.isEmpty) return;
    _prefs.setString(_ukey('yt_synced_email', uid), ytSyncedEmail);
    _prefs.setString(_ukey('yt_synced_name', uid), ytSyncedName);
    _prefs.setBool(_ukey('yt_sync_ok', uid), ytSyncOk);
    if (ytSyncedEmail.isNotEmpty) {
      _prefs.setBool(_ukey('google_linked', uid), true);
      _prefs.setString(_ukey('google_email', uid), ytSyncedEmail);
    }
    _saveTracks(_ukey('yt_synced_likes', uid), ytSyncedLikes);
    final plData = ytSyncedPlaylists
        .map((p) => {
              'id': p.id,
              'title': p.title,
              'itemCount': p.itemCount,
              'tracks': p.tracks.map((t) => t.toJson()).toList(),
            })
        .toList();
    _prefs.setString(_ukey('yt_synced_playlists', uid), jsonEncode(plData));
  }

  void _restoreYouTubeSync(String uid) {
    ytSyncedEmail = _prefs.getString(_ukey('yt_synced_email', uid)) ?? '';
    ytSyncedName = _prefs.getString(_ukey('yt_synced_name', uid)) ?? '';
    ytSyncOk = _prefs.getBool(_ukey('yt_sync_ok', uid)) ?? false;
    ytSyncedLikes = _loadTracks(_ukey('yt_synced_likes', uid));
    try {
      final raw = _prefs.getString(_ukey('yt_synced_playlists', uid)) ?? '[]';
      final arr = jsonDecode(raw) as List;
      ytSyncedPlaylists = arr.map((e) {
        final m = Map<String, dynamic>.from(e as Map);
        final trRaw = (m['tracks'] as List?) ?? const [];
        final tr = trRaw.map((x) => MishraaTrack.fromJson(Map<String, dynamic>.from(x as Map))).toList();
        return YouTubeLibraryPlaylist(
          id: (m['id'] ?? '').toString(),
          title: (m['title'] ?? 'Playlist').toString(),
          itemCount: (m['itemCount'] is num) ? (m['itemCount'] as num).toInt() : tr.length,
          tracks: tr,
        );
      }).toList();
    } catch (_) {
      ytSyncedPlaylists = [];
    }
    if (ytSyncedEmail.isNotEmpty) {
      ytSyncStatus = '✓ Signed in as $ytSyncedEmail (${ytSyncedLikes.length} likes, ${ytSyncedPlaylists.length} playlists)';
    } else {
      ytSyncStatus = '';
    }
  }

  Future<void> _silentRefreshYouTubeSync() async {
    final activeUid = session?.uid;
    if (activeUid == null || activeUid.isEmpty) return;
    if (!(session?.googleLinked ?? false) && ytSyncedEmail.isEmpty) return;
    try {
      final res = await googleYt.trySilentSignInAndSync();
      if (res == null || session?.uid != activeUid) return;
      ytSyncedEmail = res.accountEmail;
      ytSyncedName = res.accountName;
      ytSyncedLikes = res.likedTracks;
      ytSyncedPlaylists = res.playlists;
      for (final t in res.likedTracks) {
        _known[t.id] = t;
      }
      for (final pl in res.playlists) {
        for (final t in pl.tracks) {
          _known[t.id] = t;
        }
      }
      ytSyncOk = true;
      ytSyncStatus = res.syncWarning.isNotEmpty
          ? '✓ Connected as ${res.accountEmail}'
          : '✓ Synced ${res.likedTracks.length} likes & ${res.playlists.length} playlists!';
      _saveYouTubeSync(activeUid);
      notifyListeners();
    } on YouTubeSuspendedException catch (e) {
      if (session?.uid == activeUid) {
        await signOut();
        authMessage = e.message;
        showToastMsg('⚠ Account suspended');
        notifyListeners();
      }
    }
  }

  Future<File> _tempStreamFile(String trackId) async {
    final base = await getTemporaryDirectory();
    final dir = Directory('${base.path}/mishraa_stream_cache');
    if (!await dir.exists()) await dir.create(recursive: true);
    final safe = trackId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return File('${dir.path}/$safe.m4a');
  }

  Future<Directory> _downloadsDir([String? uidOverride]) async {
    final base = await getApplicationDocumentsDirectory();
    final uid = uidOverride ?? session?.uid ?? '';
    final safeUid = uid.isEmpty ? 'guest' : 'u_${uid.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')}';
    final dir = Directory('${base.path}/mishraa_downloads/$safeUid');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<File> _offlineFile(String trackId) async {
    final dir = await _downloadsDir();
    final safe = trackId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return File('${dir.path}/$safe.m4a');
  }

  Future<void> _refreshOfflineCache() async {
    final expectedUid = session?.uid;
    final dir = await _downloadsDir(expectedUid);
    final ids = <String>{};
    var totalBytes = 0;
    if (await dir.exists()) {
      for (final f in dir.listSync().whereType<File>()) {
        if (f.path.endsWith('.m4a')) {
          final len = f.lengthSync();
          if (len > 10000) {
            totalBytes += len;
            ids.add(f.uri.pathSegments.last.replaceAll('.m4a', ''));
          }
        }
      }
    }
    if (session?.uid != expectedUid) return;
    downloadedIds = ids;
    offlineSizeMb = totalBytes / (1024 * 1024);
    notifyListeners();
  }

  bool isDownloaded(String trackId) {
    final safe = trackId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return downloadedIds.contains(safe);
  }

  void _saveTracks(String key, List<MishraaTrack> list) {
    if (key.isEmpty) return;
    _prefs.setString(key, jsonEncode(list.take(150).map((t) => t.toJson()).toList()));
  }

  List<MishraaTrack> _loadTracks(String key) {
    if (key.isEmpty) return [];
    try {
      final raw = _prefs.getString(key) ?? '[]';
      final arr = jsonDecode(raw) as List;
      return arr.map((e) => MishraaTrack.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (_) {
      return [];
    }
  }

  void _savePlaylists(List<MishraaPlaylist> list) {
    final key = _ukey('playlists');
    if (key.isEmpty) return;
    _prefs.setString(key, jsonEncode(list.map((p) => p.toJson()).toList()));
  }

  List<MishraaPlaylist> _loadPlaylists(String key) {
    if (key.isEmpty) return [];
    try {
      final raw = _prefs.getString(key) ?? '[]';
      final arr = jsonDecode(raw) as List;
      return arr.map((e) => MishraaPlaylist.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (_) {
      return [];
    }
  }

  void showToastMsg(String msg) {
    toast = msg;
    notifyListeners();
    _toastTimer?.cancel();
    _toastTimer = Timer(const Duration(seconds: 3), () {
      toast = '';
      notifyListeners();
    });
  }

  void selectTab(int idx) {
    selectedTab = idx.clamp(0, 3);
    notifyListeners();
  }

  void setTheme(AppThemeOption opt) {
    theme = opt;
    final key = _ukey('theme');
    if (key.isNotEmpty) _prefs.setString(key, opt.key);
    notifyListeners();
    if (session != null) {
      unawaited(firebase.saveUserProfile(session!, opt.key));
    }
  }

  // ---- Auth ----
  void _persistSession(UserSession? s) {
    session = s;
    if (s == null) {
      _prefs.remove('auth_uid');
      _prefs.remove('auth_email');
      _prefs.remove('auth_name');
      _prefs.remove('auth_id_token');
      _prefs.remove('auth_refresh_token');
      _prefs.remove('auth_photo_url');
      _prefs.remove('auth_provider');
      _prefs.remove('auth_google_linked');
      _prefs.remove('auth_google_email');
    } else {
      _prefs.setString('auth_uid', s.uid);
      _prefs.setString('auth_email', s.email);
      _prefs.setString('auth_name', s.displayName);
      _prefs.setString('auth_id_token', s.idToken);
      _prefs.setString('auth_refresh_token', s.refreshToken);
      _prefs.setString('auth_photo_url', s.photoUrl);
      _prefs.setString('auth_provider', s.authProvider);
      _prefs.setBool('auth_google_linked', s.googleLinked);
      _prefs.setString('auth_google_email', s.googleEmail);
      if (s.googleLinked) {
        _prefs.setBool(_ukey('google_linked', s.uid), true);
        if (s.googleEmail.isNotEmpty) {
          _prefs.setString(_ukey('google_email', s.uid), s.googleEmail);
        }
      }
    }
  }

  Future<void> signIn(String email, String pass) async {
    authBusy = true;
    authMessage = '';
    googleLinkMessage = '';
    notifyListeners();
    try {
      final s = await firebase.signIn(email, pass);
      _clearInMemoryUserData();
      final localLinked = _prefs.getBool(_ukey('google_linked', s.uid)) ?? false;
      final savedGoogleEmail = _prefs.getString(_ukey('google_email', s.uid)) ?? s.googleEmail;
      final effective = s.copyWith(
        googleLinked: s.googleLinked || localLinked,
        googleEmail: savedGoogleEmail,
      );
      _persistSession(effective);
      _restoreUserScopedData(effective.uid);
      _prefs.setBool('guest_mode', false);
      guestMode = false;
      showAuthScreen = false;
      needsGoogleLink = !effective.googleLinked;
      if (needsGoogleLink) {
        showToastMsg('Continue කරන්න Google account එක link කරන්න');
      } else {
        showToastMsg('Welcome back, ${effective.displayName}! 🎵');
      }
      unawaited(_syncFromCloud(effective));
    } catch (e) {
      authMessage = e.toString().replaceFirst('Exception: ', '');
    } finally {
      authBusy = false;
      notifyListeners();
    }
  }

  Future<void> signUp(String name, String email, String pass) async {
    authBusy = true;
    authMessage = '';
    googleLinkMessage = '';
    notifyListeners();
    try {
      final s = await firebase.signUp(name, email, pass);
      _clearInMemoryUserData();
      final effective = s.copyWith(authProvider: 'password', googleLinked: false);
      _persistSession(effective);
      _restoreUserScopedData(effective.uid);
      _prefs.setBool('guest_mode', false);
      guestMode = false;
      showAuthScreen = false;
      // Mandatory Google Account linking after normal email/password signup!
      needsGoogleLink = true;
      showToastMsg('Account created! Now connect your Google account.');
    } catch (e) {
      authMessage = e.toString().replaceFirst('Exception: ', '');
    } finally {
      authBusy = false;
      notifyListeners();
    }
  }

  Future<void> resetPassword(String email) async {
    authBusy = true;
    notifyListeners();
    try {
      await firebase.resetPassword(email);
      authMessage = '✓ Reset link sent to $email';
    } catch (e) {
      authMessage = e.toString().replaceFirst('Exception: ', '');
    } finally {
      authBusy = false;
      notifyListeners();
    }
  }

  void continueAsGuest() {
    // Keep users on login screen unless already authenticated
    openLogin();
  }

  void openLogin() {
    showAuthScreen = true;
    notifyListeners();
  }

  Future<void> signOut() async {
    await googleYt.signOut();
    _persistSession(null);
    _clearInMemoryUserData();
    guestMode = false;
    needsGoogleLink = false;
    googleLinkMessage = '';
    authMessage = '';
    showAuthScreen = true;
    _prefs.setBool('guest_mode', false);
    showToastMsg('Signed out cleanly');
    notifyListeners();
  }

  Future<void> _syncFromCloud(UserSession s) async {
    final uid = s.uid;
    final active = await firebase.refreshSession(s) ?? s;
    if (session?.uid != uid) return;
    final googleLinkedRemote = active.googleLinked || await firebase.hasLinkedGoogleProvider(active);
    if (session?.uid != uid) return;
    final updatedSession = active.copyWith(googleLinked: googleLinkedRemote);
    _persistSession(updatedSession);
    if (googleLinkedRemote && needsGoogleLink) {
      needsGoogleLink = false;
    }

    final remoteTheme = await firebase.fetchUserTheme(updatedSession);
    if (session?.uid != uid) return;
    if (remoteTheme != null && remoteTheme.isNotEmpty) {
      theme = AppThemeOption.fromKey(remoteTheme);
      _prefs.setString(_ukey('theme', uid), theme.key);
    }

    final remoteLiked = await firebase.fetchLikedTracks(updatedSession);
    if (session?.uid != uid) return;
    if (remoteLiked.isNotEmpty) {
      final seen = <String>{};
      final merged = <MishraaTrack>[];
      for (final t in [...remoteLiked, ...likedTracks]) {
        if (seen.add(t.id)) {
          merged.add(t);
          _known[t.id] = t;
        }
      }
      likedTracks = merged;
      _saveTracks(_ukey('liked_tracks', uid), likedTracks);
    }

    final remotePl = await firebase.fetchPlaylists(updatedSession);
    if (session?.uid != uid) return;
    if (remotePl.isNotEmpty) {
      final seen = <String>{};
      playlists = [...remotePl, ...playlists].where((p) => seen.add(p.id)).toList();
      _savePlaylists(playlists);
    }
    notifyListeners();
  }

  // ---- Discovery & Search (YouTube Only) ----
  Future<void> refreshDiscover(String category) async {
    selectedCategory = category;
    loadingHome = true;
    notifyListeners();
    try {
      final items = await ytService.discoverByCategory(category, limit: 20, apiKey: customApiKey);
      for (final t in items) {
        _known[t.id] = t;
      }
      discoverTracks = items;
      deckATrack ??= items.isNotEmpty ? items.first : null;
      deckBTrack ??= items.length > 1 ? items[1] : null;
    } catch (e) {
      showToastMsg('⚠ Load error: ${e.toString().replaceFirst('Exception: ', '')}');
    } finally {
      loadingHome = false;
      notifyListeners();
    }
  }

  void setSearchSource(String source) {
    searchSource = 'yt';
    notifyListeners();
  }

  void onSearchChanged(String raw) {
    final q = raw.trim();
    _searchDebounce?.cancel();
    if (q.length < 2) {
      if (q.isEmpty) {
        searchQuery = '';
        searchResults = [];
        notifyListeners();
      }
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 320), () {
      unawaited(runSearch(q));
    });
  }

  Future<void> runSearch(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;
    searchQuery = q;
    searching = true;
    notifyListeners();
    try {
      final items = await ytService.searchSongs(q, limit: 22, apiKey: customApiKey);
      for (final t in items) {
        _known[t.id] = t;
      }
      if (searchQuery == q) {
        searchResults = items;
      }
    } catch (e) {
      showToastMsg('⚠ Search error: ${e.toString().replaceFirst('Exception: ', '')}');
    } finally {
      searching = false;
      notifyListeners();
    }
  }

  Future<void> openArtistProfile(String rawArtist) async {
    final clean = rawArtist.replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '').trim();
    if (clean.isEmpty) return;
    activeArtistName = clean;
    artistLoading = true;
    artistTracks = [];
    notifyListeners();
    try {
      final items = await ytService.searchSongs('$clean songs', limit: 20, apiKey: customApiKey);
      for (final t in items) {
        _known[t.id] = t;
      }
      artistTracks = items;
    } catch (e) {
      showToastMsg('⚠ Artist load error: ${e.toString().replaceFirst('Exception: ', '')}');
    } finally {
      artistLoading = false;
      notifyListeners();
    }
  }

  // ---- Queue Management & Smart Vibe Auto-Play ----
  void addToQueue(MishraaTrack track) {
    _known[track.id] = track;
    if (!queue.any((t) => t.id == track.id)) {
      queue = [...queue, track];
      notifyListeners();
    }
    showToastMsg('Added to Queue: ${track.title}');
    unawaited(_prefetchNextTrack());
  }

  void playNextInQueue(MishraaTrack track) {
    _known[track.id] = track;
    final list = List<MishraaTrack>.from(queue)..removeWhere((t) => t.id == track.id);
    final idx = list.indexWhere((t) => t.id == currentTrack?.id);
    list.insert(idx >= 0 ? idx + 1 : 0, track);
    queue = list;
    notifyListeners();
    showToastMsg('Playing Next: ${track.title}');
    unawaited(_prefetchNextTrack());
  }

  void removeFromQueue(String trackId) {
    queue = queue.where((t) => t.id != trackId).toList();
    notifyListeners();
  }

  Future<void> _autoExtendQueueForVibe(MishraaTrack seed) async {
    if (_autoQueueBusy) return;
    final idx = queue.indexWhere((t) => t.id == seed.id);
    final remaining = idx >= 0 ? (queue.length - 1 - idx) : 0;
    if (remaining >= 3) return;
    _autoQueueBusy = true;
    try {
      final cleanArtist = seed.artist.replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '').trim();
      final query = cleanArtist.isNotEmpty && cleanArtist.toLowerCase() != 'youtube music'
          ? '$cleanArtist songs mix'
          : '${seed.title} similar songs';
      final related = await ytService.searchSongs(query, limit: 12, apiKey: customApiKey);
      final existing = queue.map((t) => t.id).toSet();
      final added = <MishraaTrack>[];
      for (final t in related) {
        if (existing.add(t.id) && t.id != seed.id) {
          _known[t.id] = t;
          added.add(t);
        }
      }
      if (added.isNotEmpty) {
        queue = [...queue, ...added];
        notifyListeners();
        unawaited(_prefetchNextTrack());
      }
    } catch (_) {
    } finally {
      _autoQueueBusy = false;
    }
  }

  Future<void> _prefetchNextTrack() async {
    if (queue.isEmpty || currentTrack == null) return;
    final idx = queue.indexWhere((t) => t.id == currentTrack!.id);
    final nextIdx = idx + 1;
    if (nextIdx < 0 || nextIdx >= queue.length) return;
    final next = queue[nextIdx];
    if (next.id == _prefetchedNextId || next.source == 'local') return;
    _prefetchedNextId = next.id;
    try {
      final offline = await _offlineFile(next.id);
      if (await offline.exists()) return;
      final stream = await ytService.resolveAudioStream(next.streamRef);
      if (!stream.isHls) {
        await streamProxy.registerStream(
          key: next.id,
          url: stream.url,
          headers: stream.headers,
          mimeType: stream.mimeType,
          totalBytes: stream.totalBytes,
        );
      }
    } catch (_) {
      _prefetchedNextId = null;
    }
  }

  void toggleSmartMix() {
    smartMixEnabled = !smartMixEnabled;
    notifyListeners();
    if (smartMixEnabled) {
      showToastMsg('Auto-Mix ON • Smooth Spotify transitions');
      unawaited(_prefetchNextTrack());
    } else {
      showToastMsg('Auto-Mix OFF');
    }
  }

  Future<void> startSmartMixToNext() async {
    if (autoMixRunning || queue.length < 2) {
      if (queue.length < 2 && currentTrack != null) {
        await _autoExtendQueueForVibe(currentTrack!);
      }
      return;
    }
    final idx = queue.indexWhere((t) => t.id == currentTrack?.id);
    final nextIdx = (idx + 1) % queue.length;
    final next = queue[nextIdx];
    if (next.id == currentTrack?.id) return;

    autoMixRunning = true;
    _autoMixTimer?.cancel();
    notifyListeners();
    showToastMsg('Mixing → ${next.title}');

    try {
      final offline = await _offlineFile(next.id);
      if (await offline.exists() && await offline.length() > 10000) {
        await deckBPlayer.setFilePath(offline.path);
      } else {
        final stream = await ytService.resolveAudioStream(next.streamRef);
        if (stream.isHls) {
          await deckBPlayer.setAudioSource(
            AudioSource.uri(Uri.parse(stream.url), headers: stream.headers),
          );
        } else {
          final proxyUrl = await streamProxy.registerStream(
            key: '${next.id}_mix',
            url: stream.url,
            headers: stream.headers,
            mimeType: stream.mimeType,
            totalBytes: stream.totalBytes,
          );
          await deckBPlayer.setAudioSource(AudioSource.uri(Uri.parse(proxyUrl)));
        }
      }
      await deckBPlayer.setVolume(0.0);
      await deckBPlayer.play();

      const totalSteps = 20;
      var step = 0;
      _autoMixTimer = Timer.periodic(const Duration(milliseconds: 220), (timer) async {
        step++;
        final t = (step / totalSteps).clamp(0.0, 1.0);
        final angle = t * math.pi / 2.0;
        mainPlayer.setVolume((math.cos(angle) * volume).clamp(0.0, 1.0));
        deckBPlayer.setVolume((math.sin(angle) * volume).clamp(0.0, 1.0));
        if (step >= totalSteps) {
          timer.cancel();
          final pos = deckBPlayer.position;
          await deckBPlayer.stop();
          await mainPlayer.setVolume(volume);
          autoMixRunning = false;
          await playTrack(next, startAt: pos);
        }
      });
    } catch (_) {
      autoMixRunning = false;
      await mainPlayer.setVolume(volume);
      await playNext();
    }
  }

  // ---- Audio Playback (True Progressive Streaming via LocalStreamProxy — plays immediately!) ----
  Future<void> playTrack(MishraaTrack track, {List<MishraaTrack>? newQueue, Duration? startAt}) async {
    _known[track.id] = track;
    if (newQueue != null && newQueue.isNotEmpty) queue = List.of(newQueue);
    if (queue.isEmpty) queue = [track];

    currentTrack = track;
    deckATrack = track;
    buffering = true;
    streamCacheProgress = null;
    officialEmbedActive = false;
    _smartMixTriggeredForCurrent = false;
    _lastNotifyPosSec = -1;
    lyricsText = '';
    position = startAt ?? Duration.zero;
    positionNotifier.value = position;
    duration = Duration(seconds: track.durationSec);
    recentTracks = [track, ...recentTracks.where((t) => t.id != track.id)].take(30).toList();
    _saveTracks(_ukey('recent_tracks'), recentTracks);
    _pushMediaNotification(force: true);
    notifyListeners();

    try {
      final offline = await _offlineFile(track.id);
      if (await offline.exists() && await offline.length() > 10000) {
        await mainPlayer.setFilePath(offline.path, initialPosition: startAt);
      } else if (track.source == 'local') {
        await mainPlayer.setFilePath(track.streamRef, initialPosition: startAt);
      } else {
        final stream = await ytService.resolveAudioStream(track.streamRef);
        if (track.durationSec <= 0 && stream.durationSec > 0) {
          duration = Duration(seconds: stream.durationSec);
        }
        try {
          if (stream.isHls) {
            await mainPlayer.setAudioSource(
              AudioSource.uri(Uri.parse(stream.url), headers: stream.headers),
              initialPosition: startAt,
            );
          } else {
            final proxyUrl = await streamProxy.registerStream(
              key: track.id,
              url: stream.url,
              headers: stream.headers,
              mimeType: stream.mimeType,
              totalBytes: stream.totalBytes,
            );
            await mainPlayer.setAudioSource(
              AudioSource.uri(Uri.parse(proxyUrl)),
              initialPosition: startAt,
            );
          }
        } catch (_) {
          // Only fall back to temp cache if progressive streaming fails
          if (currentTrack?.id != track.id) return;
          final tempFile = await _tempStreamFile(track.id);
          if (!(await tempFile.exists() && await tempFile.length() > 50000)) {
            streamCacheProgress = 0.05;
            notifyListeners();
            await ytService.downloadAudioFile(
              videoId: track.streamRef,
              destination: tempFile,
              onProgress: (p) {
                if (currentTrack?.id == track.id) {
                  streamCacheProgress = p;
                  notifyListeners();
                }
              },
            );
          }
          if (currentTrack?.id != track.id) return;
          streamCacheProgress = null;
          await mainPlayer.setFilePath(tempFile.path, initialPosition: startAt);
        }
      }
      await mainPlayer.setSpeed(speed);
      _applyVolumes();
      await mainPlayer.play();
      _pushMediaNotification(force: true);
      // Background vibe auto-queue & next-track prefetch (zero UI lag!)
      unawaited(_autoExtendQueueForVibe(track));
      unawaited(_prefetchNextTrack());
    } catch (e) {
      buffering = false;
      isPlaying = false;
      streamCacheProgress = null;
      _pushMediaNotification(force: true);
      final msg = e.toString().replaceFirst('Exception: ', '');
      showToastMsg('⚠ $msg');
      notifyListeners();
    }
  }

  Future<void> toggleOfficialPlayer() async {
    final t = currentTrack;
    if (t == null) return;
    await playTrack(t);
  }

  Future<void> togglePlayPause() async {
    if (currentTrack == null) {
      if (discoverTracks.isNotEmpty) {
        await playTrack(discoverTracks.first, newQueue: discoverTracks);
      }
      return;
    }
    if (mainPlayer.playing) {
      await mainPlayer.pause();
    } else {
      await mainPlayer.play();
    }
  }

  Future<void> seekTo(Duration pos) async => mainPlayer.seek(pos);

  Future<void> playNext() async {
    if (queue.isEmpty) return;
    if (shuffle && queue.length > 1) {
      final pool = queue.where((t) => t.id != currentTrack?.id).toList();
      await playTrack(pool[math.Random().nextInt(pool.length)]);
      return;
    }
    final idx = queue.indexWhere((t) => t.id == currentTrack?.id);
    final nextIdx = idx + 1;
    if (nextIdx >= queue.length) {
      if (repeatMode == RepeatOption.all) {
        await playTrack(queue.first);
      }
      return;
    }
    await playTrack(queue[nextIdx]);
  }

  Future<void> playPrev() async {
    if (position.inSeconds > 4) {
      await seekTo(Duration.zero);
      return;
    }
    if (queue.isEmpty) return;
    final idx = queue.indexWhere((t) => t.id == currentTrack?.id);
    final prevIdx = idx <= 0 ? queue.length - 1 : idx - 1;
    await playTrack(queue[prevIdx]);
  }

  void toggleShuffle() {
    shuffle = !shuffle;
    notifyListeners();
  }

  void cycleRepeat() {
    repeatMode = switch (repeatMode) {
      RepeatOption.off => RepeatOption.all,
      RepeatOption.all => RepeatOption.one,
      RepeatOption.one => RepeatOption.off,
    };
    notifyListeners();
  }

  Future<void> setSpeed(double s) async {
    speed = s.clamp(0.75, 1.5);
    await mainPlayer.setSpeed(speed);
    notifyListeners();
  }

  void setSleepTimer(int minutes) {
    _sleepTimer?.cancel();
    sleepMinutesLeft = minutes;
    notifyListeners();
    if (minutes <= 0) {
      showToastMsg('Sleep timer off');
      return;
    }
    showToastMsg('Sleep timer: ${minutes}m');
    _sleepTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
      sleepMinutesLeft--;
      if (sleepMinutesLeft <= 0) {
        timer.cancel();
        mainPlayer.pause();
        deckBPlayer.pause();
        showToastMsg('Good night! Playback paused.');
      }
      notifyListeners();
    });
  }

  Future<void> loadLyrics() async {
    final t = currentTrack;
    if (t == null) return;
    lyricsLoading = true;
    notifyListeners();
    final res = await ytService.fetchLyrics(t.title, t.artist);
    lyricsText = res.isNotEmpty ? res : 'No synced lyrics found for "${t.title}".';
    lyricsLoading = false;
    notifyListeners();
  }

  MishraaTrack? trackById(String id) => _known[id];

  // ---- Dual-Deck DJ Mix Lab ----
  Future<void> loadDeckB(MishraaTrack track) async {
    deckBTrack = track;
    notifyListeners();
    try {
      final offline = await _offlineFile(track.id);
      if (await offline.exists() && await offline.length() > 10000) {
        await deckBPlayer.setFilePath(offline.path);
      } else {
        final stream = await ytService.resolveAudioStream(track.streamRef);
        if (stream.isHls) {
          await deckBPlayer.setAudioSource(
            AudioSource.uri(Uri.parse(stream.url), headers: stream.headers),
          );
        } else {
          final proxyUrl = await streamProxy.registerStream(
            key: '${track.id}_b',
            url: stream.url,
            headers: stream.headers,
            mimeType: stream.mimeType,
            totalBytes: stream.totalBytes,
          );
          await deckBPlayer.setAudioSource(AudioSource.uri(Uri.parse(proxyUrl)));
        }
      }
      _applyVolumes();
      await deckBPlayer.play();
      showToastMsg('Deck B ready: ${track.title}');
    } catch (e) {
      showToastMsg('Deck B error: ${e.toString().replaceFirst('Exception: ', '')}');
    }
  }

  Future<void> toggleDeckB() async {
    if (deckBPlayer.playing) {
      await deckBPlayer.pause();
    } else if (deckBTrack != null) {
      _applyVolumes();
      await deckBPlayer.play();
    } else if (discoverTracks.length > 1) {
      await loadDeckB(discoverTracks[1]);
    }
  }

  void setCrossfader(double v) {
    crossfader = v.clamp(0.0, 1.0);
    _applyVolumes();
    notifyListeners();
  }

  void setVolume(double v) {
    volume = v.clamp(0.0, 1.0);
    _applyVolumes();
    notifyListeners();
  }

  void _applyVolumes() {
    if (selectedTab == 2) {
      final angle = crossfader * math.pi / 2.0;
      mainPlayer.setVolume((math.cos(angle) * volume).clamp(0.0, 1.0));
      deckBPlayer.setVolume((math.sin(angle) * volume).clamp(0.0, 1.0));
    } else {
      mainPlayer.setVolume(volume);
      deckBPlayer.setVolume(0.0);
    }
  }

  void triggerAutoMix() {
    _autoMixTimer?.cancel();
    final target = crossfader < 0.5 ? 1.0 : 0.0;
    if (target == 1.0 && !deckBPlayer.playing && deckBTrack != null) deckBPlayer.play();
    if (target == 0.0 && !mainPlayer.playing && deckATrack != null) mainPlayer.play();
    final start = crossfader;
    var step = 0;
    const totalSteps = 25;
    autoMixRunning = true;
    notifyListeners();
    _autoMixTimer = Timer.periodic(const Duration(milliseconds: 120), (timer) {
      step++;
      setCrossfader(start + (target - start) * (step / totalSteps));
      if (step >= totalSteps) {
        timer.cancel();
        autoMixRunning = false;
        showToastMsg(target == 1.0 ? 'Auto-Mix → Deck B 🎛' : 'Auto-Mix → Deck A 🎛');
        notifyListeners();
      }
    });
  }

  // ---- Google YouTube Account Sync (OAuth youtube.readonly) ----
  Future<void> connectYouTubeAccount() async {
    if (ytSyncBusy) return;
    final activeUid = session?.uid;
    ytSyncBusy = true;
    ytSyncOk = false;
    ytSyncStatus = 'Connecting Google account...';
    notifyListeners();
    try {
      final res = await googleYt.signInAndSync();
      if (session?.uid != activeUid) return;
      ytSyncedEmail = res.accountEmail;
      ytSyncedName = res.accountName;
      ytSyncedLikes = res.likedTracks;
      ytSyncedPlaylists = res.playlists;
      for (final t in res.likedTracks) {
        _known[t.id] = t;
      }
      for (final pl in res.playlists) {
        for (final t in pl.tracks) {
          _known[t.id] = t;
        }
      }
      ytSyncOk = true;
      ytSyncStatus = res.syncWarning.isNotEmpty
          ? '✓ Connected as ${res.accountEmail}'
          : '✓ Synced ${res.likedTracks.length} likes & ${res.playlists.length} playlists!';
      if (session != null) {
        _persistSession(
          session!.copyWith(
            googleLinked: true,
            googleEmail: res.accountEmail,
            photoUrl: res.photoUrl.isNotEmpty ? res.photoUrl : session!.photoUrl,
          ),
        );
      }
      _saveYouTubeSync(activeUid);
      showToastMsg(
        res.syncWarning.isNotEmpty
            ? 'Google connected ✓ (${res.accountEmail})'
            : 'YouTube Synced ✓ (${res.playlists.length} playlists)',
      );
    } on YouTubeSuspendedException catch (e) {
      ytSyncOk = false;
      ytSyncStatus = e.message;
      showToastMsg('⚠ Suspended YouTube account blocked');
    } catch (e) {
      ytSyncOk = false;
      final raw = e.toString().replaceFirst('Exception: ', '');
      if (raw.contains('10') || raw.toLowerCase().contains('developer') || raw.toLowerCase().contains('client')) {
        ytSyncStatus = 'Add Android OAuth Client ID (com.mishraa.app + SHA-1) in Google Cloud Console (ms-dev-os-2026) to enable Google YouTube sync.';
      } else {
        ytSyncStatus = 'Sync error: $raw';
      }
      showToastMsg('Google sign-in failed');
    } finally {
      ytSyncBusy = false;
      notifyListeners();
    }
  }

  Future<void> disconnectYouTubeAccount() async {
    await googleYt.signOut();
    ytSyncedEmail = '';
    ytSyncedName = '';
    ytSyncedLikes = [];
    ytSyncedPlaylists = [];
    ytSyncOk = false;
    ytSyncStatus = 'Disconnected.';
    _saveYouTubeSync();
    notifyListeners();
    showToastMsg('YouTube account disconnected');
  }

  // ---- Downloads ----
  Future<void> downloadTrack(MishraaTrack track) async {
    if (isDownloaded(track.id)) {
      showToastMsg('Already saved offline ✓');
      return;
    }
    _known[track.id] = track;
    downloadProgress = {...downloadProgress, track.id: 0.05};
    notifyListeners();
    try {
      final dest = await _offlineFile(track.id);
      if (track.source == 'audius') {
        await audius.downloadMp3(
          trackId: track.streamRef,
          destination: dest,
          onProgress: (p) {
            downloadProgress = {...downloadProgress, track.id: p};
            notifyListeners();
          },
        );
      } else {
        await ytService.downloadAudioFile(
          videoId: track.streamRef,
          destination: dest,
          onProgress: (p) {
            downloadProgress = {...downloadProgress, track.id: p};
            notifyListeners();
          },
        );
      }
      downloadProgress = Map.of(downloadProgress)..remove(track.id);
      await _refreshOfflineCache();
      showToastMsg('⬇ Saved offline: ${track.title}');
    } catch (e) {
      downloadProgress = Map.of(downloadProgress)..remove(track.id);
      showToastMsg('✕ Download error: ${e.toString().replaceFirst('Exception: ', '')}');
      notifyListeners();
    }
  }

  Future<void> deleteDownload(String trackId) async {
    final f = await _offlineFile(trackId);
    if (await f.exists()) await f.delete();
    await _refreshOfflineCache();
    showToastMsg('Deleted offline file');
  }

  List<MishraaTrack> get offlineTracks {
    final pool = <String, MishraaTrack>{};
    for (final t in [...discoverTracks, ...searchResults, ...likedTracks, ...recentTracks]) {
      if (isDownloaded(t.id)) pool[t.id] = t;
    }
    return pool.values.toList();
  }

  // ---- Likes & Playlists ----
  bool isLiked(String id) => likedTracks.any((t) => t.id == id);

  void toggleLike(MishraaTrack t) {
    _known[t.id] = t;
    final exists = isLiked(t.id);
    if (exists) {
      likedTracks = likedTracks.where((x) => x.id != t.id).toList();
      showToastMsg('Removed from Liked');
    } else {
      likedTracks = [t, ...likedTracks];
      showToastMsg('♥ Added to Liked Songs');
    }
    _saveTracks(_ukey('liked_tracks'), likedTracks);
    notifyListeners();
    if (session != null) {
      if (exists) {
        unawaited(firebase.removeLikedTrack(session!, t.id));
      } else {
        unawaited(firebase.saveLikedTrack(session!, t));
      }
    }
  }

  void createPlaylist(String name, String desc) {
    if (name.trim().isEmpty) return;
    final p = MishraaPlaylist(
      id: 'pl_${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}',
      name: name.trim(),
      description: desc.trim(),
      colorHex: '#FF2E63',
    );
    playlists = [p, ...playlists];
    _savePlaylists(playlists);
    notifyListeners();
    if (session != null) unawaited(firebase.savePlaylist(session!, p));
    showToastMsg('Playlist created: ${p.name}');
  }

  void addTrackToPlaylist(String playlistId, MishraaTrack t) {
    _known[t.id] = t;
    playlists = playlists.map((p) {
      if (p.id == playlistId && !p.trackIds.contains(t.id)) {
        final updated = p.copyWith(trackIds: [...p.trackIds, t.id]);
        if (session != null) unawaited(firebase.savePlaylist(session!, updated));
        return updated;
      }
      return p;
    }).toList();
    _savePlaylists(playlists);
    showToastMsg('Added to playlist');
    notifyListeners();
  }

  void deletePlaylist(String id) {
    playlists = playlists.where((p) => p.id != id).toList();
    _savePlaylists(playlists);
    if (session != null) unawaited(firebase.deletePlaylist(session!, id));
    notifyListeners();
  }

  List<MishraaTrack> tracksForIds(List<String> ids) =>
      ids.map((id) => _known[id]).whereType<MishraaTrack>().toList();

  void saveYouTubeApiKey(String key) {
    final trimmed = key.trim();
    customApiKey = trimmed;
    if (trimmed.isEmpty) {
      _prefs.remove('custom_api_key');
      customApiOk = false;
      customApiStatus = 'Cleared — using youtube_explode_dart fallback.';
      showToastMsg('API Key cleared');
    } else {
      _prefs.setString('custom_api_key', trimmed);
      customApiOk = true;
      customApiStatus = '✓ Saved locally on device (never uploaded to GitHub).';
      showToastMsg('YouTube API Key saved locally ✓');
    }
    notifyListeners();
    unawaited(refreshDiscover(selectedCategory));
  }

  Future<void> testYouTubeApiKey(String key) async {
    if (testingApi) return;
    testingApi = true;
    customApiOk = false;
    customApiStatus = 'Testing YouTube Data API v3...';
    notifyListeners();
    final res = await ytService.testApiKey(key);
    testingApi = false;
    customApiOk = res.ok;
    customApiStatus = res.message;
    notifyListeners();
    showToastMsg(res.ok ? 'YouTube Data API v3 connected! ✓' : 'Key test failed');
  }

  void clearYouTubeApiKey() {
    customApiKey = '';
    _prefs.remove('custom_api_key');
    customApiOk = false;
    customApiStatus = 'Cleared — using youtube_explode_dart fallback.';
    showToastMsg('API Key cleared');
    notifyListeners();
    unawaited(refreshDiscover(selectedCategory));
  }

  // ---- GitHub Auto-Updater ----
  Future<void> checkForUpdate({bool silent = false}) async {
    if (checkingUpdate) return;
    checkingUpdate = true;
    notifyListeners();
    try {
      final info = await updater.checkForUpdate();
      updateInfo = info;
      showUpdateDialog = info != null;
      if (!silent) {
        showToastMsg(info == null
            ? 'Mishraa v${AppConstants.versionName} is up to date! ✓'
            : '🚀 Update v${info.versionName} ready!');
      }
    } catch (_) {
      if (!silent) showToastMsg('Could not check updates.');
    } finally {
      checkingUpdate = false;
      notifyListeners();
    }
  }

  void dismissUpdateDialog() {
    showUpdateDialog = false;
    notifyListeners();
  }

  Future<void> downloadAndInstallUpdate() async {
    final info = updateInfo;
    if (info == null || updatingApk) return;
    updatingApk = true;
    updateProgress = 0;
    updateStatus = 'Downloading APK...';
    notifyListeners();
    try {
      final file = await updater.downloadApk(
        url: info.apkUrl,
        onProgress: (pct, dl, tot) {
          updateProgress = pct;
          updateStatus = tot > 0
              ? '${dl.toStringAsFixed(1)} / ${tot.toStringAsFixed(1)} MB (${(pct * 100).toStringAsFixed(0)}%)'
              : '${dl.toStringAsFixed(1)} MB...';
          notifyListeners();
        },
      );
      downloadedApk = file;
      updatingApk = false;
      updateStatus = 'Ready to install!';
      notifyListeners();
      final launched = await updater.installApk(file);
      if (!launched) {
        showToastMsg('Allow "Install unknown apps", then tap Install.');
      }
    } catch (e) {
      updatingApk = false;
      updateStatus = '✕ $e';
      notifyListeners();
    }
  }

  Future<void> retryInstall() async {
    if (downloadedApk == null) return;
    final launched = await updater.installApk(downloadedApk!);
    if (!launched) showToastMsg('Enable "Install unknown apps" first.');
  }

  /// Direct Google Sign-In / Sign-Up:
  /// 1) Verifies YouTube account is NOT suspended (blocks suspended YT accounts only)
  /// 2) Creates/logs into a REAL Firebase Auth account with Google's name, email & photo
  /// 3) Isolates all local/cloud data to that Firebase UID and goes straight to Home
  Future<void> signInWithGoogle() async {
    if (authBusy) return;
    authBusy = true;
    authMessage = '';
    googleLinkMessage = '';
    notifyListeners();
    try {
      final res = await googleYt.signInAndSync();
      if (res.idToken.isEmpty) {
        throw Exception('Google ID Token ලැබුණේ නැහැ. OAuth Web Client ID configuration check කරන්න.');
      }

      final fbSession = await firebase.signInWithGoogleIdToken(
        googleIdToken: res.idToken,
        fallbackName: res.accountName,
        fallbackEmail: res.accountEmail,
        photoUrl: res.photoUrl,
      );

      _clearInMemoryUserData();
      _persistSession(fbSession);
      _restoreUserScopedData(fbSession.uid);

      ytSyncedEmail = res.accountEmail;
      ytSyncedName = res.accountName;
      ytSyncedLikes = res.likedTracks;
      ytSyncedPlaylists = res.playlists;
      for (final t in res.likedTracks) {
        _known[t.id] = t;
      }
      for (final pl in res.playlists) {
        for (final t in pl.tracks) {
          _known[t.id] = t;
        }
      }
      ytSyncOk = true;
      ytSyncStatus = res.syncWarning.isNotEmpty
          ? '✓ Connected as ${res.accountEmail}'
          : '✓ Synced ${res.likedTracks.length} likes & ${res.playlists.length} playlists!';
      _saveYouTubeSync(fbSession.uid);

      guestMode = false;
      _prefs.setBool('guest_mode', false);
      showAuthScreen = false;
      needsGoogleLink = false; // Google signup/login never needs a second link step!
      showToastMsg('Welcome, ${fbSession.displayName}! 🎵');
      unawaited(_syncFromCloud(fbSession));
    } on YouTubeSuspendedException catch (e) {
      authMessage = e.message;
      showToastMsg('⚠ Suspended YouTube account blocked');
    } catch (e) {
      await googleYt.signOut();
      final raw = e.toString().replaceFirst('Exception: ', '');
      if (raw.contains('10') || raw.toLowerCase().contains('developer')) {
        authMessage = 'Android OAuth Client ID (com.mishraa.app + SHA-1) Google Cloud Console එකේ verify කරන්න.';
      } else {
        authMessage = raw;
      }
    } finally {
      authBusy = false;
      notifyListeners();
    }
  }

  /// Mandatory Google Account linking step for users who signed up with Email/Password.
  /// Blocks suspended YouTube accounts, links Google to their Firebase user when possible,
  /// syncs their YouTube library under their UID, and unlocks Home.
  Future<void> linkGoogleAccountForCurrentUser() async {
    final current = session;
    if (current == null || authBusy) return;
    authBusy = true;
    googleLinkMessage = '';
    notifyListeners();
    try {
      final res = await googleYt.signInAndSync();
      if (session?.uid != current.uid) return;

      UserSession updated = current.copyWith(
        googleLinked: true,
        googleEmail: res.accountEmail,
        photoUrl: res.photoUrl.isNotEmpty ? res.photoUrl : current.photoUrl,
      );
      if (res.idToken.isNotEmpty) {
        final linked = await firebase.linkGoogleToCurrentUser(
          current: current,
          googleIdToken: res.idToken,
          googleEmail: res.accountEmail,
          photoUrl: res.photoUrl,
        );
        if (linked != null) {
          updated = linked;
        }
      }
      _persistSession(updated);
      ytSyncedEmail = res.accountEmail;
      ytSyncedName = res.accountName;
      ytSyncedLikes = res.likedTracks;
      ytSyncedPlaylists = res.playlists;
      for (final t in res.likedTracks) {
        _known[t.id] = t;
      }
      for (final pl in res.playlists) {
        for (final t in pl.tracks) {
          _known[t.id] = t;
        }
      }
      ytSyncOk = true;
      ytSyncStatus = res.syncWarning.isNotEmpty
          ? '✓ Connected as ${res.accountEmail}'
          : '✓ Synced ${res.likedTracks.length} likes & ${res.playlists.length} playlists!';
      _saveYouTubeSync(updated.uid);

      needsGoogleLink = false;
      showAuthScreen = false;
      showToastMsg('Google account linked! Welcome home, ${updated.displayName} 🎵');
      unawaited(_syncFromCloud(updated));
    } on YouTubeSuspendedException catch (e) {
      googleLinkMessage = e.message;
      showToastMsg('⚠ Suspended YouTube account blocked');
    } catch (e) {
      googleLinkMessage = e.toString().replaceFirst('Exception: ', '');
    } finally {
      authBusy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _sleepTimer?.cancel();
    _autoMixTimer?.cancel();
    _searchDebounce?.cancel();
    positionNotifier.dispose();
    unawaited(_mediaChannel.invokeMethod('dismiss').catchError((_) => null));
    unawaited(streamProxy.dispose());
    mainPlayer.dispose();
    deckBPlayer.dispose();
    ytService.dispose();
    super.dispose();
  }
}
