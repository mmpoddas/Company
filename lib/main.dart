import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import 'controller.dart';
import 'models.dart';
import 'widgets/official_player_widget.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MishraaApp());
}

const _bgBase = Color(0xFF07080E);
const _bgSurface = Color(0xFF12131C);
const _bgElevated = Color(0xFF1A1C28);
const _textMuted = Color(0xFFA0A8B8);
const _borderColor = Color(0x28FFFFFF);

String _fmt(Duration d) {
  final s = d.inSeconds < 0 ? 0 : d.inSeconds;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

String _greetingLabel(String name) {
  final h = DateTime.now().hour;
  final period = h < 12
      ? 'GOOD MORNING'
      : h < 17
          ? 'GOOD AFTERNOON'
          : 'GOOD EVENING';
  final clean = name.trim().isEmpty ? 'LISTENER' : name.trim().split(' ').first.toUpperCase();
  return '$period, $clean';
}

class MishraaApp extends StatefulWidget {
  const MishraaApp({super.key});

  @override
  State<MishraaApp> createState() => _MishraaAppState();
}

class _MishraaAppState extends State<MishraaApp> {
  final MishraaController c = MishraaController();

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final t = c.theme;
        return MaterialApp(
          title: 'Mishraa',
          debugShowCheckedModeBanner: false,
          theme: ThemeData.dark().copyWith(
            scaffoldBackgroundColor: _bgBase,
            colorScheme: ColorScheme.dark(
              primary: t.primary,
              secondary: t.secondary,
              surface: _bgSurface,
            ),
          ),
          home: _MishraaShell(c: c),
        );
      },
    );
  }
}

// =========================================================================
// LIQUID GLASS PRIMITIVES
// =========================================================================
class _AmbientBackdrop extends StatelessWidget {
  const _AmbientBackdrop({required this.theme, required this.child});
  final AppThemeOption theme;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _bgBase,
      child: Stack(
        children: [
          Positioned(
            top: -120,
            left: -100,
            child: _glowOrb(340, theme.secondary.withValues(alpha: 0.18)),
          ),
          Positioned(
            top: 240,
            right: -130,
            child: _glowOrb(320, const Color(0xFF06B6D4).withValues(alpha: 0.14)),
          ),
          Positioned(
            bottom: 90,
            left: -90,
            child: _glowOrb(290, theme.primary.withValues(alpha: 0.15)),
          ),
          Positioned.fill(child: child),
        ],
      ),
    );
  }

  Widget _glowOrb(double size, Color color) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, Colors.transparent]),
        ),
      ),
    );
  }
}

class _GlassBox extends StatelessWidget {
  const _GlassBox({
    required this.child,
    this.radius = 22,
    this.padding,
    this.margin,
    this.blur = 20,
    this.fillAlpha = 0.08,
    this.borderAlpha = 0.18,
    this.tintColor,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double blur;
  final double fillAlpha;
  final double borderAlpha;
  final Color? tintColor;

  @override
  Widget build(BuildContext context) {
    final base = tintColor ?? Colors.white;
    return Container(
      margin: margin,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              color: base.withValues(alpha: fillAlpha),
              border: Border.all(
                color: Colors.white.withValues(alpha: borderAlpha),
                width: 0.9,
              ),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: fillAlpha + 0.05),
                  base.withValues(alpha: math.max(0.03, fillAlpha - 0.02)),
                ],
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _GlassCircleBtn extends StatelessWidget {
  const _GlassCircleBtn({
    required this.size,
    required this.onTap,
    required this.child,
    this.fillAlpha = 0.14,
  });

  final double size;
  final VoidCallback onTap;
  final Widget child;
  final double fillAlpha;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: fillAlpha),
              border: Border.all(color: Colors.white.withValues(alpha: 0.22), width: 0.9),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _MishraaShell extends StatelessWidget {
  const _MishraaShell({required this.c});
  final MishraaController c;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgBase,
      body: _AmbientBackdrop(
        theme: c.theme,
        child: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              if (c.showAuthScreen)
                _AuthScreen(c: c)
              else ...[
                IndexedStack(
                  index: c.selectedTab,
                  children: [
                    _HomeScreen(c: c),
                    _SearchScreen(c: c),
                    _MixLabScreen(c: c),
                    _LibraryScreen(c: c),
                    _ProfileScreen(c: c),
                  ],
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (c.officialEmbedActive && c.currentTrack?.source == 'ytmusic')
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                          child: _GlassBox(
                            radius: 20,
                            blur: 24,
                            fillAlpha: 0.22,
                            borderAlpha: 0.3,
                            tintColor: const Color(0xFF0E101E),
                            padding: const EdgeInsets.all(6),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(8, 2, 4, 6),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.play_circle_filled_rounded, color: Color(0xFFFF2E63), size: 16),
                                      const SizedBox(width: 6),
                                      const Expanded(
                                        child: Text(
                                          'Official YouTube Player • Full Song',
                                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white),
                                        ),
                                      ),
                                      GestureDetector(
                                        onTap: c.toggleOfficialPlayer,
                                        child: const Padding(
                                          padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          child: Text('Native', style: TextStyle(fontSize: 11, color: Color(0xFF7DD3FC), fontWeight: FontWeight.w700)),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                OfficialYouTubeEmbed(
                                  videoId: c.currentTrack!.streamRef,
                                  height: 158,
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (c.currentTrack != null) _MiniPlayer(c: c),
                      _BottomNav(c: c),
                    ],
                  ),
                ),
              ],
              if (c.showUpdateDialog && c.updateInfo != null) _UpdateModal(c: c),
              if (c.toast.isNotEmpty)
                Positioned(
                  top: 12,
                  left: 20,
                  right: 20,
                  child: Center(
                    child: _GlassBox(
                      radius: 18,
                      blur: 24,
                      fillAlpha: 0.2,
                      borderAlpha: 0.3,
                      tintColor: c.theme.primary,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      child: Text(
                        c.toast,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// =========================================================================
// SHARED ARTWORK & TRACK ROW
// =========================================================================
class _Artwork extends StatelessWidget {
  const _Artwork({required this.track, required this.size, this.radius = 14});
  final MishraaTrack? track;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final hash = (track?.id ?? 'm').hashCode.abs();
    final colors = [
      const Color(0xFFFF2E63),
      const Color(0xFF9333EA),
      const Color(0xFF06B6D4),
      const Color(0xFF1DB954),
      const Color(0xFFF59E0B),
    ];
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [colors[hash % colors.length], colors[(hash + 1) % colors.length]],
          ),
        ),
        child: (track?.artworkUrl.isNotEmpty == true)
            ? Image.network(
                track!.artworkUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Icon(Icons.music_note_rounded, color: Colors.white70, size: size * 0.42),
              )
            : Icon(Icons.music_note_rounded, color: Colors.white70, size: size * 0.42),
      ),
    );
  }
}

class _TrackRow extends StatelessWidget {
  const _TrackRow({
    required this.c,
    required this.track,
    required this.queue,
    this.showDeleteOffline = false,
  });

  final MishraaController c;
  final MishraaTrack track;
  final List<MishraaTrack> queue;
  final bool showDeleteOffline;

  @override
  Widget build(BuildContext context) {
    final current = c.currentTrack?.id == track.id;
    final liked = c.isLiked(track.id);
    final dl = c.isDownloaded(track.id);
    final prog = c.downloadProgress[track.id];

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => c.playTrack(track, newQueue: queue),
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: current ? Colors.white.withValues(alpha: 0.11) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: current ? Border.all(color: Colors.white.withValues(alpha: 0.18), width: 0.8) : null,
        ),
        child: Row(
          children: [
            _Artwork(track: track, size: 50, radius: 12),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: current ? Colors.white : Colors.white.withValues(alpha: 0.94),
                      fontWeight: current ? FontWeight.w700 : FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          track.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: _textMuted, fontSize: 12),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          dl
                              ? 'OFFLINE'
                              : track.source == 'audius'
                                  ? 'MP3'
                                  : (track.durationSec > 0 ? _fmt(Duration(seconds: track.durationSec)) : 'AUDIO'),
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                            color: dl
                                ? const Color(0xFF4ADE80)
                                : track.source == 'audius'
                                    ? const Color(0xFF38BDF8)
                                    : _textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: 19),
              color: liked ? c.theme.primary : Colors.white60,
              onPressed: () => c.toggleLike(track),
            ),
            if (prog != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(value: prog, strokeWidth: 2, color: Colors.white),
                ),
              )
            else if (showDeleteOffline)
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, size: 19, color: Colors.redAccent),
                onPressed: () => c.deleteDownload(track.id),
              )
            else
              IconButton(
                icon: Icon(dl ? Icons.download_done_rounded : Icons.download_rounded, size: 19),
                color: dl ? const Color(0xFF4ADE80) : Colors.white60,
                onPressed: () => c.downloadTrack(track),
              ),
            IconButton(
              icon: const Icon(Icons.more_horiz_rounded, size: 20, color: Colors.white60),
              onPressed: () => _showTrackOptionsSheet(context, c, track),
            ),
          ],
        ),
      ),
    );
  }
}

void _showTrackOptionsSheet(BuildContext context, MishraaController c, MishraaTrack t) {
  final dl = c.isDownloaded(t.id);
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (ctx) => ListenableBuilder(
      listenable: c,
      builder: (_, _) => _GlassBox(
        radius: 28,
        blur: 28,
        fillAlpha: 0.14,
        borderAlpha: 0.24,
        tintColor: const Color(0xFF141524),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(color: Colors.white30, borderRadius: BorderRadius.circular(99)),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _Artwork(track: t, size: 52, radius: 12),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                      Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _textMuted, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(color: Colors.white12),
            ListTile(
              leading: Icon(dl ? Icons.download_done_rounded : Icons.download_rounded, color: dl ? const Color(0xFF4ADE80) : Colors.white),
              title: Text(dl ? 'Saved in Offline Vault' : 'Download Offline (M4A)'),
              onTap: () {
                Navigator.pop(ctx);
                c.downloadTrack(t);
              },
            ),
            ListTile(
              leading: const Icon(Icons.playlist_add_rounded, color: Colors.white),
              title: const Text('Add to Playlist'),
              onTap: () {
                Navigator.pop(ctx);
                _showAddToPlaylistSheet(context, c, t);
              },
            ),
            ListTile(
              leading: Icon(Icons.shuffle_rounded, color: c.shuffle ? c.theme.primary : Colors.white),
              title: Text(c.shuffle ? 'Shuffle: On' : 'Shuffle: Off'),
              onTap: c.toggleShuffle,
            ),
            ListTile(
              leading: Icon(
                c.repeatMode == RepeatOption.one ? Icons.repeat_one_rounded : Icons.repeat_rounded,
                color: c.repeatMode != RepeatOption.off ? c.theme.primary : Colors.white,
              ),
              title: Text('Repeat: ${c.repeatMode.name.toUpperCase()}'),
              onTap: c.cycleRepeat,
            ),
            ListTile(
              leading: Icon(Icons.bedtime_rounded, color: c.sleepMinutesLeft > 0 ? c.theme.primary : Colors.white),
              title: Text(c.sleepMinutesLeft > 0 ? 'Sleep Timer (${c.sleepMinutesLeft}m left)' : 'Sleep Timer'),
              onTap: () {
                Navigator.pop(ctx);
                _showSleepTimerDialog(context, c);
              },
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  const Text('Speed', style: TextStyle(fontSize: 13, color: _textMuted)),
                  Expanded(
                    child: Slider(
                      value: c.speed,
                      min: 0.75,
                      max: 1.5,
                      activeColor: Colors.white,
                      inactiveColor: Colors.white24,
                      onChanged: c.setSpeed,
                    ),
                  ),
                  Text('${c.speed.toStringAsFixed(2)}x', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

void _showSleepTimerDialog(BuildContext context, MishraaController c) {
  showDialog(
    context: context,
    builder: (ctx) => SimpleDialog(
      backgroundColor: _bgElevated,
      title: const Text('Sleep Timer'),
      children: [0, 10, 20, 30, 60]
          .map(
            (m) => SimpleDialogOption(
              onPressed: () {
                c.setSleepTimer(m);
                Navigator.pop(ctx);
              },
              child: Text(m == 0 ? 'Off' : '$m minutes'),
            ),
          )
          .toList(),
    ),
  );
}

void _showAddToPlaylistSheet(BuildContext context, MishraaController c, MishraaTrack t) {
  showModalBottomSheet(
    context: context,
    backgroundColor: _bgElevated,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Add to Playlist', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          if (c.playlists.isEmpty)
            const Text('No playlists yet. Create one below!', style: TextStyle(color: _textMuted)),
          ...c.playlists.map(
            (p) => ListTile(
              title: Text(p.name, style: const TextStyle(color: Colors.white)),
              trailing: Text('${p.trackIds.length}', style: const TextStyle(color: _textMuted)),
              onTap: () {
                c.addTrackToPlaylist(p.id, t);
                Navigator.pop(ctx);
              },
            ),
          ),
          const SizedBox(height: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: c.theme.primary),
            onPressed: () {
              Navigator.pop(ctx);
              _showCreatePlaylistDialog(context, c);
            },
            child: const Text('+ New Playlist', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    ),
  );
}

void _showCreatePlaylistDialog(BuildContext context, MishraaController c) {
  final nameCtrl = TextEditingController();
  final descCtrl = TextEditingController();
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: _bgElevated,
      title: const Text('New Playlist'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Playlist Name')),
          TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Description (optional)')),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: c.theme.primary),
          onPressed: () {
            c.createPlaylist(nameCtrl.text, descCtrl.text);
            Navigator.pop(ctx);
          },
          child: const Text('Create', style: TextStyle(color: Colors.white)),
        ),
      ],
    ),
  );
}

void _showLyricsSheet(BuildContext context, MishraaController c, MishraaTrack t) {
  c.loadLyrics();
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => ListenableBuilder(
      listenable: c,
      builder: (_, _) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.72,
        child: _GlassBox(
          radius: 30,
          blur: 32,
          fillAlpha: 0.16,
          borderAlpha: 0.25,
          tintColor: const Color(0xFF101220),
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(color: Colors.white30, borderRadius: BorderRadius.circular(99)),
                ),
              ),
              const SizedBox(height: 14),
              Text('Lyrics', style: TextStyle(color: Colors.white.withValues(alpha: 0.65), fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.5)),
              Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              Expanded(
                child: c.lyricsLoading
                    ? const Center(child: CircularProgressIndicator(color: Colors.white))
                    : SingleChildScrollView(
                        child: Text(
                          c.lyricsText,
                          style: const TextStyle(fontSize: 17, height: 1.75, fontWeight: FontWeight.w600, color: Colors.white),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

void _showQueueSheet(BuildContext context, MishraaController c) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => ListenableBuilder(
      listenable: c,
      builder: (_, _) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.68,
        child: _GlassBox(
          radius: 30,
          blur: 32,
          fillAlpha: 0.16,
          borderAlpha: 0.25,
          tintColor: const Color(0xFF101220),
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(color: Colors.white30, borderRadius: BorderRadius.circular(99)),
                ),
              ),
              const SizedBox(height: 14),
              const Text('Playing Next', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              Text('${c.queue.length} tracks in queue', style: const TextStyle(color: _textMuted, fontSize: 12)),
              const SizedBox(height: 10),
              Expanded(
                child: c.queue.isEmpty
                    ? const Center(child: Text('Queue is empty', style: TextStyle(color: _textMuted)))
                    : ListView.builder(
                        itemCount: c.queue.length,
                        itemBuilder: (_, i) => _TrackRow(c: c, track: c.queue[i], queue: c.queue),
                      ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

// =========================================================================
// AUTH SCREEN (Firebase ms-dev-os-2026)
// =========================================================================
class _AuthScreen extends StatefulWidget {
  const _AuthScreen({required this.c});
  final MishraaController c;

  @override
  State<_AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<_AuthScreen> {
  bool isRegister = false;
  bool showPass = false;
  final nameCtrl = TextEditingController();
  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();

  @override
  void dispose() {
    nameCtrl.dispose();
    emailCtrl.dispose();
    passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Container(
              width: 82,
              height: 82,
              decoration: BoxDecoration(
                gradient: c.theme.gradient,
                borderRadius: BorderRadius.circular(26),
                boxShadow: [BoxShadow(color: c.theme.primary.withValues(alpha: 0.4), blurRadius: 28)],
              ),
              child: const Icon(Icons.graphic_eq_rounded, color: Colors.white, size: 42),
            ),
            const SizedBox(height: 16),
            const Text('Mishraa', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -0.6)),
            const Text('Liquid Glass • Audio Stream • Offline • Mix Lab', style: TextStyle(color: _textMuted, fontSize: 12)),
            const SizedBox(height: 24),
            _GlassBox(
              radius: 28,
              blur: 24,
              fillAlpha: 0.08,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      for (final entry in [(false, 'Sign In'), (true, 'Create Account')])
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => isRegister = entry.$1),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                gradient: isRegister == entry.$1 ? c.theme.gradient : null,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                entry.$2,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: isRegister == entry.$1 ? Colors.white : _textMuted,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (isRegister) ...[
                    TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Display Name', border: OutlineInputBorder())),
                    const SizedBox(height: 10),
                  ],
                  TextField(controller: emailCtrl, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email Address', border: OutlineInputBorder())),
                  const SizedBox(height: 10),
                  TextField(
                    controller: passCtrl,
                    obscureText: !showPass,
                    decoration: InputDecoration(
                      labelText: 'Password (6+ chars)',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(showPass ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setState(() => showPass = !showPass),
                      ),
                    ),
                  ),
                  if (c.authMessage.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(c.authMessage, style: TextStyle(color: c.authMessage.startsWith('✓') ? Colors.greenAccent : Colors.redAccent, fontSize: 12)),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: c.theme.primary, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                      onPressed: c.authBusy
                          ? null
                          : () => isRegister
                              ? c.signUp(nameCtrl.text, emailCtrl.text, passCtrl.text)
                              : c.signIn(emailCtrl.text, passCtrl.text),
                      child: c.authBusy
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : Text(isRegister ? 'Create Mishraa Account' : 'Sign In with Firebase', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  if (!isRegister)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(onPressed: () => c.resetPassword(emailCtrl.text), child: const Text('Forgot password?', style: TextStyle(color: _textMuted, fontSize: 12))),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: c.continueAsGuest,
              child: const Text('Continue as Guest (Listen now) →', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }
}

// =========================================================================
// HOME SCREEN (Liquid Glass Layout)
// =========================================================================
class _HomeScreen extends StatelessWidget {
  const _HomeScreen({required this.c});
  final MishraaController c;

  @override
  Widget build(BuildContext context) {
    final cats = ['All', 'Audius MP3', 'Sinhala', 'Hindi', 'Tamil', 'English', 'Rap/EDM', 'Acoustic'];
    final hero = c.currentTrack ?? (c.discoverTracks.isNotEmpty ? c.discoverTracks.first : null);
    final isHeroCurrent = hero != null && c.currentTrack?.id == hero.id;
    final picks = c.discoverTracks.take(10).toList();
    final recentPool = c.recentTracks.isNotEmpty ? c.recentTracks.take(8).toList() : c.discoverTracks.skip(1).take(6).toList();
    final initial = (c.session?.displayName ?? 'M').trim().isNotEmpty
        ? (c.session?.displayName ?? 'M').trim().substring(0, 1).toUpperCase()
        : 'M';

    return RefreshIndicator(
      color: c.theme.primary,
      backgroundColor: _bgElevated,
      onRefresh: () => c.refreshDiscover(c.selectedCategory),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 175),
        children: [
          // Top row: avatar
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              GestureDetector(
                onTap: () => c.selectTab(4),
                child: Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: c.theme.gradient,
                    border: Border.all(color: Colors.white.withValues(alpha: 0.45), width: 1.3),
                  ),
                  child: Text(initial, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          // Greeting pill
          Align(
            alignment: Alignment.centerLeft,
            child: _GlassBox(
              radius: 99,
              blur: 14,
              fillAlpha: 0.1,
              borderAlpha: 0.16,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4.5),
              child: Text(
                _greetingLabel(c.session?.displayName ?? 'LISTENER'),
                style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1.1, color: Colors.white70),
              ),
            ),
          ),
          const SizedBox(height: 6),
          // Home title + search icon
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Home', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -0.9)),
              Row(
                children: [
                  if (c.loadingHome)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: c.theme.primary)),
                    ),
                  IconButton(
                    icon: const Icon(Icons.search_rounded, color: Colors.white70, size: 28),
                    onPressed: () => c.selectTab(1),
                  ),
                ],
              ),
            ],
          ),
          if (c.updateInfo != null) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => c.checkForUpdate(silent: false),
              child: _GlassBox(
                radius: 18,
                tintColor: c.theme.primary,
                fillAlpha: 0.24,
                borderAlpha: 0.35,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    const Icon(Icons.system_update_rounded, color: Colors.white, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('Update v${c.updateInfo!.versionName} Available — Tap to install!', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5)),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),

          // Listen Now Hero Card
          const Text('Listen Now', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.3)),
          const SizedBox(height: 12),
          if (hero != null)
            GestureDetector(
              onTap: () {
                if (isHeroCurrent) {
                  _openNowPlayingModal(context, c);
                } else {
                  c.playTrack(hero, newQueue: c.discoverTracks);
                }
              },
              child: _ListenNowCard(c: c, track: hero, isCurrent: isHeroCurrent),
            )
          else if (!c.loadingHome)
            _GlassBox(
              radius: 26,
              padding: const EdgeInsets.all(24),
              child: Row(
                children: [
                  const Expanded(child: Text('Pull down or tap Refresh to load trending music.', style: TextStyle(color: _textMuted))),
                  IconButton(icon: const Icon(Icons.refresh_rounded, color: Colors.white), onPressed: () => c.refreshDiscover(c.selectedCategory)),
                ],
              ),
            ),

          const SizedBox(height: 22),

          // Top Picks for You
          if (picks.isNotEmpty) ...[
            const Text('Top Picks for You', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.3)),
            const SizedBox(height: 12),
            SizedBox(
              height: 228,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: picks.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) => _TopPickCard(c: c, track: picks[i], queue: c.discoverTracks),
              ),
            ),
            const SizedBox(height: 18),
          ],

          // Category Glass Pills
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: cats.map((cat) {
                final sel = cat == c.selectedCategory;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () => c.refreshDiscover(cat),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(99),
                        gradient: sel ? c.theme.gradient : null,
                        color: sel ? null : Colors.white.withValues(alpha: 0.08),
                        border: Border.all(
                          color: sel ? Colors.white.withValues(alpha: 0.35) : Colors.white.withValues(alpha: 0.14),
                          width: 0.9,
                        ),
                      ),
                      child: Text(
                        cat,
                        style: TextStyle(color: sel ? Colors.white : Colors.white70, fontSize: 12, fontWeight: sel ? FontWeight.w700 : FontWeight.w500),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 22),

          // Recently Played Pills
          if (recentPool.isNotEmpty) ...[
            const Text('Recently Played', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.3)),
            const SizedBox(height: 12),
            SizedBox(
              height: 68,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: recentPool.length + c.playlists.take(3).length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, i) {
                  if (i < c.playlists.take(3).length) {
                    final p = c.playlists[i];
                    return GestureDetector(
                      onTap: () {
                        final list = c.tracksForIds(p.trackIds);
                        if (list.isNotEmpty) c.playTrack(list.first, newQueue: list);
                      },
                      child: _GlassBox(
                        radius: 18,
                        blur: 16,
                        fillAlpha: 0.09,
                        padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(gradient: c.theme.gradient, borderRadius: BorderRadius.circular(12)),
                              child: const Icon(Icons.queue_music_rounded, color: Colors.white, size: 24),
                            ),
                            const SizedBox(width: 10),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 132),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Playlist', style: TextStyle(color: _textMuted, fontSize: 10, fontWeight: FontWeight.w600)),
                                  Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                                  Text('${p.trackIds.length} songs', style: const TextStyle(color: _textMuted, fontSize: 10)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  final t = recentPool[i - c.playlists.take(3).length];
                  return GestureDetector(
                    onTap: () => c.playTrack(t, newQueue: recentPool),
                    child: _GlassBox(
                      radius: 18,
                      blur: 16,
                      fillAlpha: 0.09,
                      padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Stack(
                            alignment: Alignment.bottomRight,
                            children: [
                              _Artwork(track: t, size: 50, radius: 12),
                              Padding(
                                padding: const EdgeInsets.all(3),
                                child: Container(
                                  width: 16,
                                  height: 16,
                                  decoration: BoxDecoration(color: Colors.black54, shape: BoxShape.circle, border: Border.all(color: Colors.white54, width: 0.6)),
                                  child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 11),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 10),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 132),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(t.genre.isEmpty ? 'Song' : t.genre, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _textMuted, fontSize: 10, fontWeight: FontWeight.w600)),
                                Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                                Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _textMuted, fontSize: 10)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 22),
          ],

          // All Tracks List
          if (c.discoverTracks.isNotEmpty) ...[
            Text('${c.selectedCategory == "All" ? "Trending" : c.selectedCategory} Tracks', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.3)),
            const SizedBox(height: 10),
            ...c.discoverTracks.map((t) => _TrackRow(c: c, track: t, queue: c.discoverTracks)),
          ],
        ],
      ),
    );
  }
}

class _ListenNowCard extends StatelessWidget {
  const _ListenNowCard({required this.c, required this.track, required this.isCurrent});
  final MishraaController c;
  final MishraaTrack track;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final playingNow = isCurrent && c.isPlaying;
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: Stack(
        children: [
          if (track.artworkUrl.isNotEmpty)
            Positioned.fill(
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                child: Image.network(
                  track.artworkUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(color: _bgElevated),
                ),
              ),
            ),
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.black.withValues(alpha: 0.45),
                    c.theme.secondary.withValues(alpha: 0.28),
                    const Color(0xFF0E101C).withValues(alpha: 0.72),
                  ],
                ),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: Colors.white.withValues(alpha: 0.24), width: 1),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.42), blurRadius: 18, offset: const Offset(0, 8))],
                  ),
                  child: _Artwork(track: track, size: 118, radius: 18),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.artist.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1.0),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        track.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800, height: 1.18, letterSpacing: -0.3),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${isCurrent ? "Currently playing" : "Featured"} • ${track.album}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                      ),
                      if (track.durationSec > 0) ...[
                        const SizedBox(height: 2),
                        Text(_fmt(Duration(seconds: track.durationSec)), style: const TextStyle(color: Colors.white60, fontSize: 11)),
                      ],
                      const SizedBox(height: 10),
                      GestureDetector(
                        onTap: () => isCurrent ? c.togglePlayPause() : c.playTrack(track, newQueue: c.discoverTracks),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(99),
                            color: Colors.white.withValues(alpha: 0.24),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.36), width: 0.9),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(playingNow ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 18),
                              const SizedBox(width: 5),
                              Text(playingNow ? 'Pause' : 'Play', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TopPickCard extends StatelessWidget {
  const _TopPickCard({required this.c, required this.track, required this.queue});
  final MishraaController c;
  final MishraaTrack track;
  final List<MishraaTrack> queue;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => c.playTrack(track, newQueue: queue),
      child: SizedBox(
        width: 152,
        child: _GlassBox(
          radius: 22,
          blur: 18,
          fillAlpha: 0.08,
          borderAlpha: 0.16,
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                alignment: Alignment.bottomRight,
                children: [
                  _Artwork(track: track, size: 130, radius: 15),
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: _GlassCircleBtn(
                      size: 32,
                      fillAlpha: 0.32,
                      onTap: () => c.playTrack(track, newQueue: queue),
                      child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 19),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _textMuted, fontSize: 11)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  track.genre.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: Colors.white70),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =========================================================================
// SEARCH SCREEN
// =========================================================================
class _SearchScreen extends StatefulWidget {
  const _SearchScreen({required this.c});
  final MishraaController c;

  @override
  State<_SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<_SearchScreen> {
  final ctrl = TextEditingController();

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final quick = [
      ('Sinhala Hits', const Color(0xFFFF2E63)),
      ('Arijit Singh', const Color(0xFF9333EA)),
      ('Tamil Viral', const Color(0xFFF59E0B)),
      ('Lo-Fi Chill', const Color(0xFF06B6D4)),
      ('Workout EDM', const Color(0xFF1DB954)),
      ('Acoustic Mix', const Color(0xFF3B82F6)),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 175),
      children: [
        const Text('Search', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -0.7)),
        const SizedBox(height: 12),
        _GlassBox(
          radius: 18,
          fillAlpha: 0.1,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: TextField(
            controller: ctrl,
            textInputAction: TextInputAction.search,
            onSubmitted: c.runSearch,
            decoration: InputDecoration(
              hintText: 'Sinhala, Hindi, English, artists...',
              hintStyle: const TextStyle(color: _textMuted),
              prefixIcon: Icon(Icons.search_rounded, color: c.theme.primary),
              suffixIcon: c.searching
                  ? Padding(
                      padding: const EdgeInsets.all(14),
                      child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: c.theme.primary)),
                    )
                  : IconButton(icon: const Icon(Icons.arrow_forward_rounded), onPressed: () => c.runSearch(ctrl.text)),
              border: InputBorder.none,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            ('all', 'All Sources'),
            ('audius', 'Audius MP3'),
            ('yt', 'YouTube'),
          ].map((e) {
            final sel = c.searchSource == e.$1;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () => c.setSearchSource(e.$1),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6.5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(99),
                    gradient: sel ? c.theme.gradient : null,
                    color: sel ? null : Colors.white.withValues(alpha: 0.08),
                    border: Border.all(color: Colors.white.withValues(alpha: sel ? 0.35 : 0.14)),
                  ),
                  child: Text(e.$2, style: TextStyle(color: sel ? Colors.white : Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w700)),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        if (c.searchResults.isEmpty && !c.searching)
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 2.05,
            children: quick.map((e) {
              return GestureDetector(
                onTap: () {
                  ctrl.text = e.$1;
                  c.runSearch(e.$1);
                },
                child: Container(
                  padding: const EdgeInsets.all(14),
                  alignment: Alignment.bottomLeft,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [e.$2.withValues(alpha: 0.85), e.$2.withValues(alpha: 0.35)],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.2), width: 0.9),
                  ),
                  child: Text(e.$1, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                ),
              );
            }).toList(),
          )
        else ...[
          Text('${c.searchResults.length} results', style: const TextStyle(color: _textMuted, fontSize: 12)),
          const SizedBox(height: 8),
          ...c.searchResults.map((t) => _TrackRow(c: c, track: t, queue: c.searchResults)),
        ],
      ],
    );
  }
}

// =========================================================================
// DUAL-DECK DJ MIX LAB
// =========================================================================
class _MixLabScreen extends StatelessWidget {
  const _MixLabScreen({required this.c});
  final MishraaController c;

  @override
  Widget build(BuildContext context) {
    final pool = <MishraaTrack>[...c.likedTracks, ...c.discoverTracks].take(14).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 175),
      children: [
        const Text('Mix Lab', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -0.7)),
        const Text('Dual-Deck DJ Crossfader • Auto-Mix • Speed', style: TextStyle(color: _textMuted, fontSize: 12)),
        const SizedBox(height: 16),
        Row(
          children: [
            _deckCard('DECK A', c.deckATrack, c.isPlaying, c.togglePlayPause),
            const SizedBox(width: 12),
            _deckCard('DECK B', c.deckBTrack, c.deckBPlaying, c.toggleDeckB),
          ],
        ),
        const SizedBox(height: 14),
        _GlassBox(
          radius: 24,
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('A ${((1 - c.crossfader) * 100).round()}%', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  Text('CROSSFADER', style: TextStyle(color: c.theme.primary, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.1)),
                  Text('B ${(c.crossfader * 100).round()}%', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ],
              ),
              Slider(value: c.crossfader, activeColor: Colors.white, inactiveColor: Colors.white24, onChanged: c.setCrossfader),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: c.theme.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: c.autoMixRunning ? null : c.triggerAutoMix,
                  icon: const Icon(Icons.graphic_eq_rounded, color: Colors.white),
                  label: Text(c.autoMixRunning ? 'Mixing...' : '✨ Auto-Fade Mix', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text('Speed', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  Expanded(
                    child: Slider(value: c.speed, min: 0.75, max: 1.5, activeColor: c.theme.secondary, inactiveColor: Colors.white24, onChanged: c.setSpeed),
                  ),
                  Text('${c.speed.toStringAsFixed(2)}x', style: TextStyle(color: c.theme.primary, fontWeight: FontWeight.bold, fontSize: 12)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const Text('Load into Deck A / B', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        ...pool.map(
          (t) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _GlassBox(
              radius: 16,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                children: [
                  _Artwork(track: t, size: 40, radius: 9),
                  const SizedBox(width: 10),
                  Expanded(child: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                  TextButton(onPressed: () => c.playTrack(t), child: Text('A', style: TextStyle(color: c.theme.primary, fontWeight: FontWeight.bold))),
                  TextButton(onPressed: () => c.loadDeckB(t), child: Text('B', style: TextStyle(color: c.theme.secondary, fontWeight: FontWeight.bold))),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _deckCard(String label, MishraaTrack? t, bool playing, VoidCallback onTap) {
    return Expanded(
      child: _GlassBox(
        radius: 22,
        tintColor: playing ? c.theme.primary : null,
        fillAlpha: playing ? 0.16 : 0.08,
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Text(label, style: TextStyle(color: playing ? Colors.white : _textMuted, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.1)),
            const SizedBox(height: 10),
            _Artwork(track: t, size: 80, radius: 16),
            const SizedBox(height: 8),
            Text(t?.title ?? 'Empty', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: playing ? c.theme.primary : Colors.white.withValues(alpha: 0.14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
              ),
              onPressed: onTap,
              icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 18),
              label: Text(playing ? 'Pause' : 'Play', style: const TextStyle(color: Colors.white, fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }
}

// =========================================================================
// LIBRARY SCREEN
// =========================================================================
class _LibraryScreen extends StatefulWidget {
  const _LibraryScreen({required this.c});
  final MishraaController c;

  @override
  State<_LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<_LibraryScreen> {
  String section = 'liked';

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final offline = c.offlineTracks;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 175),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Library', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -0.7)),
            _GlassCircleBtn(
              size: 40,
              onTap: () => _showCreatePlaylistDialog(context, c),
              child: const Icon(Icons.add_rounded, color: Colors.white),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ('liked', 'Liked (${c.likedTracks.length})'),
              ('offline', 'Offline (${offline.length})'),
              ('playlists', 'Playlists (${c.playlists.length})'),
              ('youtube', 'YouTube Sync (${c.ytSyncedPlaylists.length})'),
            ].map((e) {
              final sel = section == e.$1;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GestureDetector(
                  onTap: () => setState(() => section = e.$1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(99),
                      gradient: sel ? c.theme.gradient : null,
                      color: sel ? null : Colors.white.withValues(alpha: 0.08),
                      border: Border.all(color: Colors.white.withValues(alpha: sel ? 0.35 : 0.14)),
                    ),
                    child: Text(e.$2, style: TextStyle(color: sel ? Colors.white : Colors.white70, fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),
        if (section == 'liked') ...[
          if (c.likedTracks.isEmpty) const Text('Tap ♥ on any song to save it here!', style: TextStyle(color: _textMuted)),
          ...c.likedTracks.map((t) => _TrackRow(c: c, track: t, queue: c.likedTracks)),
        ] else if (section == 'offline') ...[
          Text('Offline Storage: ${c.offlineSizeMb.toStringAsFixed(1)} MB', style: const TextStyle(color: _textMuted, fontSize: 12)),
          const SizedBox(height: 8),
          if (offline.isEmpty) const Text('Tap ⬇ on any song to download offline!', style: TextStyle(color: _textMuted)),
          ...offline.map((t) => _TrackRow(c: c, track: t, queue: offline, showDeleteOffline: true)),
        ] else if (section == 'youtube') ...[
          _GlassBox(
            radius: 22,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  c.ytSyncedEmail.isNotEmpty
                      ? '✓ Connected: ${c.ytSyncedEmail}'
                      : 'Connect YouTube Account (Google)',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Official Google OAuth (youtube.readonly) syncs your YouTube & YouTube Music playlists and liked videos into Mishraa.',
                  style: TextStyle(color: _textMuted, fontSize: 11.5, height: 1.4),
                ),
                if (c.ytSyncStatus.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    c.ytSyncStatus,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: c.ytSyncOk ? const Color(0xFF4ADE80) : const Color(0xFFFBBF24),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: c.theme.primary),
                        onPressed: c.ytSyncBusy ? null : c.connectYouTubeAccount,
                        icon: const Icon(Icons.sync_rounded, color: Colors.white, size: 18),
                        label: Text(
                          c.ytSyncBusy
                              ? 'Syncing...'
                              : (c.ytSyncedEmail.isNotEmpty ? 'Refresh Sync' : 'Connect Google'),
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    if (c.ytSyncedEmail.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      OutlinedButton(onPressed: c.disconnectYouTubeAccount, child: const Text('Unlink')),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (c.ytSyncedPlaylists.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text('Your YouTube Playlists', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            ...c.ytSyncedPlaylists.map((pl) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _GlassBox(
                    radius: 20,
                    padding: const EdgeInsets.all(8),
                    child: ListTile(
                      leading: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(gradient: c.theme.gradient, borderRadius: BorderRadius.circular(14)),
                        child: const Icon(Icons.play_lesson_rounded, color: Colors.white),
                      ),
                      title: Text(pl.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('${pl.tracks.length} loaded (${pl.itemCount} total)', style: const TextStyle(color: _textMuted, fontSize: 11.5)),
                      onTap: () {
                        if (pl.tracks.isNotEmpty) c.playTrack(pl.tracks.first, newQueue: pl.tracks);
                      },
                    ),
                  ),
                )),
          ],
          if (c.ytSyncedLikes.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Liked on YouTube (${c.ytSyncedLikes.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            ...c.ytSyncedLikes.map((t) => _TrackRow(c: c, track: t, queue: c.ytSyncedLikes)),
          ],
        ] else ...[
          if (c.playlists.isEmpty)
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: c.theme.primary),
              onPressed: () => _showCreatePlaylistDialog(context, c),
              child: const Text('+ Create First Playlist', style: TextStyle(color: Colors.white)),
            ),
          ...c.playlists.map((p) {
            final tracks = c.tracksForIds(p.trackIds);
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _GlassBox(
                radius: 20,
                padding: const EdgeInsets.all(8),
                child: ListTile(
                  leading: Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(gradient: c.theme.gradient, borderRadius: BorderRadius.circular(14)),
                    child: const Icon(Icons.queue_music_rounded, color: Colors.white),
                  ),
                  title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${p.trackIds.length} songs', style: const TextStyle(color: _textMuted, fontSize: 12)),
                  trailing: IconButton(icon: const Icon(Icons.delete_outline_rounded), onPressed: () => c.deletePlaylist(p.id)),
                  onTap: () {
                    if (tracks.isNotEmpty) c.playTrack(tracks.first, newQueue: tracks);
                  },
                ),
              ),
            );
          }),
        ],
      ],
    );
  }
}

// =========================================================================
// PROFILE SCREEN
// =========================================================================
class _ProfileScreen extends StatefulWidget {
  const _ProfileScreen({required this.c});
  final MishraaController c;

  @override
  State<_ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<_ProfileScreen> {
  late final TextEditingController _apiKeyCtrl;

  @override
  void initState() {
    super.initState();
    _apiKeyCtrl = TextEditingController(text: widget.c.customApiKey);
  }

  @override
  void dispose() {
    _apiKeyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final hasKey = c.customApiKey.trim().isNotEmpty;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 175),
      children: [
        const Text('Profile', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -0.7)),
        const SizedBox(height: 14),
        _GlassBox(
          radius: 24,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(shape: BoxShape.circle, gradient: c.theme.gradient),
                    child: Text((c.session?.displayName ?? 'M').substring(0, 1).toUpperCase(), style: const TextStyle(fontSize: 22, color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.session?.displayName ?? 'Guest Listener', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        Text(c.session?.email ?? 'Sign in to sync with Firebase', style: const TextStyle(color: _textMuted, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (c.session != null)
                OutlinedButton(onPressed: c.signOut, child: const Text('Sign Out'))
              else
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: c.theme.primary),
                  onPressed: c.openLogin,
                  child: const Text('Sign In / Register (Firebase)', style: TextStyle(color: Colors.white)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _GlassBox(
          radius: 24,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Theme Accent', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(height: 10),
              Row(
                children: AppThemeOption.values.map((opt) {
                  final sel = opt == c.theme;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => c.setTheme(opt),
                      child: Container(
                        height: 46,
                        margin: const EdgeInsets.only(right: 6),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          gradient: opt.gradient,
                          borderRadius: BorderRadius.circular(14),
                          border: sel ? Border.all(color: Colors.white, width: 2.5) : null,
                        ),
                        child: Text(opt.label.split(' ').first, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _GlassBox(
          radius: 24,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('🚀 App Updates (GitHub Auto-Updater)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(height: 4),
              const Text('Installed: v${AppConstants.versionName} (Build ${AppConstants.versionCode}) • Liquid Glass', style: TextStyle(color: _textMuted, fontSize: 12)),
              Text(
                hasKey ? 'Discovery: Official YouTube Data API v3 + explode fallback' : 'Audio: Multi-client InnerTube + youtube_explode_dart',
                style: const TextStyle(color: _textMuted, fontSize: 11),
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: c.theme.primary),
                onPressed: c.checkingUpdate ? null : () => c.checkForUpdate(silent: false),
                icon: const Icon(Icons.system_update_rounded, color: Colors.white),
                label: Text(c.checkingUpdate ? 'Checking...' : 'Check for Updates Now', style: const TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _GlassBox(
          radius: 24,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('▶ YouTube Account Sync (Google OAuth)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(height: 4),
              Text(
                c.ytSyncedEmail.isNotEmpty
                    ? 'Connected as ${c.ytSyncedEmail} (${c.ytSyncedPlaylists.length} playlists, ${c.ytSyncedLikes.length} likes).'
                    : 'Sign in with Google (youtube.readonly) to import your YouTube / YouTube Music playlists & liked videos.',
                style: const TextStyle(color: _textMuted, fontSize: 11, height: 1.4),
              ),
              if (c.ytSyncStatus.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  c.ytSyncStatus,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: c.ytSyncOk ? const Color(0xFF4ADE80) : const Color(0xFFFBBF24),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: c.theme.primary),
                      onPressed: c.ytSyncBusy ? null : c.connectYouTubeAccount,
                      icon: const Icon(Icons.account_circle_rounded, color: Colors.white, size: 18),
                      label: Text(
                        c.ytSyncBusy
                            ? 'Syncing...'
                            : (c.ytSyncedEmail.isNotEmpty ? 'Refresh YouTube Sync' : 'Connect YouTube (Google)'),
                        style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  if (c.ytSyncedEmail.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    OutlinedButton(onPressed: c.disconnectYouTubeAccount, child: const Text('Unlink')),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _GlassBox(
          radius: 24,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('🔑 YouTube Data API v3 Key (Local Only)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(height: 4),
              const Text(
                'Stored ONLY on your phone (never sent to GitHub or Firestore). When set, Mishraa uses Official YouTube Data API v3 for ultra-fast LK Trending & Search (with automatic fallback).',
                style: TextStyle(color: _textMuted, fontSize: 11, height: 1.4),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _apiKeyCtrl,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                  labelText: 'API Key (AIza...)',
                  border: OutlineInputBorder(),
                ),
              ),
              if (c.customApiStatus.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  c.customApiStatus,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: c.customApiOk ? const Color(0xFF4ADE80) : const Color(0xFFFBBF24),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: c.testingApi ? null : () => c.testYouTubeApiKey(_apiKeyCtrl.text),
                      child: Text(c.testingApi ? 'Testing...' : 'Test Key'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: c.theme.primary),
                      onPressed: () => c.saveYouTubeApiKey(_apiKeyCtrl.text),
                      child: const Text('Save', style: TextStyle(color: Colors.white)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: hasKey || _apiKeyCtrl.text.isNotEmpty
                        ? () {
                            _apiKeyCtrl.clear();
                            c.clearYouTubeApiKey();
                          }
                        : null,
                    child: const Text('Clear'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// =========================================================================
// FLOATING LIQUID GLASS MINI-PLAYER & NOW PLAYING SHEET
// =========================================================================
void _openNowPlayingModal(BuildContext context, MishraaController c) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    builder: (_) => ListenableBuilder(listenable: c, builder: (_, _) => _NowPlayingSheet(c: c)),
  );
}

class _MiniPlayer extends StatelessWidget {
  const _MiniPlayer({required this.c});
  final MishraaController c;

  @override
  Widget build(BuildContext context) {
    final t = c.currentTrack!;
    final durMs = math.max(1, c.duration.inMilliseconds);
    final pct = (c.position.inMilliseconds / durMs).clamp(0.0, 1.0);
    return GestureDetector(
      onTap: () => _openNowPlayingModal(context, c),
      child: _GlassBox(
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        radius: 26,
        blur: 28,
        fillAlpha: 0.14,
        borderAlpha: 0.24,
        tintColor: const Color(0xFF141626),
        padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
        child: Row(
          children: [
            _Artwork(track: t, size: 44, radius: 12),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                  Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 11.5)),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: pct,
                      minHeight: 2.5,
                      backgroundColor: Colors.white24,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: c.togglePlayPause,
              icon: c.buffering
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : Icon(c.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 28),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: c.playNext,
              icon: const Icon(Icons.fast_forward_rounded, color: Colors.white, size: 26),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () => c.selectTab(2),
              icon: const Icon(Icons.podcasts_rounded, color: Colors.white70, size: 21),
            ),
          ],
        ),
      ),
    );
  }
}

class _NowPlayingSheet extends StatelessWidget {
  const _NowPlayingSheet({required this.c});
  final MishraaController c;

  @override
  Widget build(BuildContext context) {
    final t = c.currentTrack;
    if (t == null) return const SizedBox.shrink();
    final durMs = math.max(1000, c.duration.inMilliseconds);
    final posMs = c.position.inMilliseconds.clamp(0, durMs);
    final remaining = Duration(milliseconds: math.max(0, durMs - posMs));
    final size = MediaQuery.of(context).size;
    final artSize = math.min(size.width - 68, size.height * 0.37).clamp(220.0, 315.0);

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(36)),
      child: SizedBox(
        height: size.height * 0.96,
        child: Stack(
          children: [
            // Full-bleed blurred artwork backdrop
            Positioned.fill(
              child: t.artworkUrl.isNotEmpty
                  ? Transform.scale(
                      scale: 1.3,
                      child: ImageFiltered(
                        imageFilter: ImageFilter.blur(sigmaX: 54, sigmaY: 54),
                        child: Image.network(
                          t.artworkUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(color: const Color(0xFF141226)),
                        ),
                      ),
                    )
                  : Container(color: const Color(0xFF141226)),
            ),
            // Rich ambient obsidian gradient scrim
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0xFF101024).withValues(alpha: 0.62),
                      c.theme.secondary.withValues(alpha: 0.28),
                      const Color(0xFF0A1424).withValues(alpha: 0.72),
                      const Color(0xFF070812).withValues(alpha: 0.88),
                    ],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 20),
                child: Column(
                  children: [
                    // Drag handle
                    Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(color: Colors.white30, borderRadius: BorderRadius.circular(99)),
                    ),
                    const SizedBox(height: 12),
                    // Top bar
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _GlassCircleBtn(
                          size: 38,
                          onTap: () => Navigator.pop(context),
                          child: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 24),
                        ),
                        const Text(
                          'NOW PLAYING',
                          style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.8),
                        ),
                        _GlassCircleBtn(
                          size: 38,
                          onTap: () => _showTrackOptionsSheet(context, c, t),
                          child: const Icon(Icons.more_horiz_rounded, color: Colors.white, size: 20),
                        ),
                      ],
                    ),
                    const Spacer(),
                    // Hero rounded album artwork
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: [
                          BoxShadow(
                            color: c.theme.primary.withValues(alpha: 0.22),
                            blurRadius: 48,
                            spreadRadius: 2,
                          ),
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.55),
                            blurRadius: 34,
                            offset: const Offset(0, 18),
                          ),
                        ],
                      ),
                      child: _Artwork(track: t, size: artSize, radius: 28),
                    ),
                    if (t.source == 'ytmusic') ...[
                      const SizedBox(height: 12),
                      GestureDetector(
                        onTap: () {
                          final turningOn = !c.officialEmbedActive;
                          c.toggleOfficialPlayer();
                          if (turningOn) Navigator.pop(context);
                        },
                        child: _GlassBox(
                          radius: 99,
                          blur: 14,
                          fillAlpha: c.officialEmbedActive ? 0.24 : 0.1,
                          borderAlpha: 0.22,
                          tintColor: c.officialEmbedActive ? c.theme.primary : Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                c.officialEmbedActive ? Icons.headphones_rounded : Icons.play_circle_outline_rounded,
                                color: Colors.white,
                                size: 15,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                c.officialEmbedActive ? 'Switch to Native Audio' : 'Official Player (No 403)',
                                style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const Spacer(),
                    // Title, artist, Like & Options glass circles
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.3),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                t.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white70, fontSize: 15, fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        _GlassCircleBtn(
                          size: 38,
                          onTap: () => c.toggleLike(t),
                          child: Icon(
                            c.isLiked(t.id) ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                            color: c.isLiked(t.id) ? c.theme.primary : Colors.white,
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _GlassCircleBtn(
                          size: 38,
                          onTap: () => _showTrackOptionsSheet(context, c, t),
                          child: const Icon(Icons.more_horiz_rounded, color: Colors.white, size: 19),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Thin crisp progress scrubber
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 4,
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                        activeTrackColor: Colors.white,
                        inactiveTrackColor: Colors.white24,
                        thumbColor: Colors.white,
                      ),
                      child: Slider(
                        value: posMs.toDouble(),
                        min: 0,
                        max: durMs.toDouble(),
                        onChanged: (v) => c.seekTo(Duration(milliseconds: v.round())),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(_fmt(c.position), style: const TextStyle(color: Colors.white60, fontSize: 11.5, fontWeight: FontWeight.w600)),
                          Text('-${_fmt(remaining)}', style: const TextStyle(color: Colors.white60, fontSize: 11.5, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    // Main transport controls (<< [glass ||] >>)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        IconButton(
                          iconSize: 44,
                          icon: const Icon(Icons.fast_rewind_rounded, color: Colors.white),
                          onPressed: c.playPrev,
                        ),
                        _GlassCircleBtn(
                          size: 78,
                          fillAlpha: 0.2,
                          onTap: c.togglePlayPause,
                          child: c.buffering
                              ? const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.8))
                              : Icon(c.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 42),
                        ),
                        IconButton(
                          iconSize: 44,
                          icon: const Icon(Icons.fast_forward_rounded, color: Colors.white),
                          onPressed: c.playNext,
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    // Real Volume slider
                    Row(
                      children: [
                        const Icon(Icons.volume_mute_rounded, color: Colors.white60, size: 20),
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 4,
                              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                              overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                              activeTrackColor: Colors.white,
                              inactiveTrackColor: Colors.white24,
                              thumbColor: Colors.white,
                            ),
                            child: Slider(
                              value: c.volume,
                              onChanged: c.setVolume,
                            ),
                          ),
                        ),
                        const Icon(Icons.volume_up_rounded, color: Colors.white60, size: 20),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Bottom 3-icon toolbar: Lyrics / Mix Lab / Queue
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chat_bubble_outline_rounded, color: Colors.white70, size: 24),
                          onPressed: () => _showLyricsSheet(context, c, t),
                        ),
                        IconButton(
                          icon: const Icon(Icons.podcasts_rounded, color: Colors.white70, size: 25),
                          onPressed: () {
                            Navigator.pop(context);
                            c.selectTab(2);
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.format_list_bulleted_rounded, color: Colors.white70, size: 26),
                          onPressed: () => _showQueueSheet(context, c),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =========================================================================
// FROSTED BOTTOM NAVIGATION BAR
// =========================================================================
class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.c});
  final MishraaController c;

  @override
  Widget build(BuildContext context) {
    final items = [
      (Icons.home_rounded, 'Home'),
      (Icons.grid_view_rounded, 'Browse'),
      (Icons.podcasts_rounded, 'Mix'),
      (Icons.library_music_rounded, 'Library'),
      (Icons.person_rounded, 'Profile'),
    ];
    final padBottom = MediaQuery.of(context).padding.bottom;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
        child: Container(
          padding: EdgeInsets.only(top: 8, bottom: math.max(10, padBottom)),
          decoration: BoxDecoration(
            color: const Color(0xFF0A0B14).withValues(alpha: 0.78),
            border: const Border(top: BorderSide(color: _borderColor, width: 0.7)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(items.length, (i) {
              final sel = c.selectedTab == i;
              return GestureDetector(
                onTap: () => c.selectTab(i),
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      sel
                          ? ShaderMask(
                              shaderCallback: (bounds) => LinearGradient(
                                colors: [const Color(0xFF60A5FA), c.theme.secondary, c.theme.primary],
                              ).createShader(bounds),
                              child: Icon(items[i].$1, color: Colors.white, size: 24),
                            )
                          : Icon(items[i].$1, color: Colors.white54, size: 23),
                      const SizedBox(height: 2),
                      Text(
                        items[i].$2,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                          color: sel ? const Color(0xFF7DD3FC) : Colors.white54,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _UpdateModal extends StatelessWidget {
  const _UpdateModal({required this.c});
  final MishraaController c;

  @override
  Widget build(BuildContext context) {
    final info = c.updateInfo!;
    return ColoredBox(
      color: Colors.black54,
      child: Center(
        child: _GlassBox(
          margin: const EdgeInsets.all(24),
          radius: 26,
          blur: 28,
          fillAlpha: 0.16,
          borderAlpha: 0.28,
          tintColor: const Color(0xFF141528),
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('New Update Ready! 🚀', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              Text('Mishraa v${info.versionName}', style: TextStyle(color: c.theme.primary, fontWeight: FontWeight.w600, fontSize: 13)),
              const SizedBox(height: 10),
              Text(info.notes, style: const TextStyle(color: _textMuted, fontSize: 12)),
              if (c.updatingApk || c.updateStatus.isNotEmpty) ...[
                const SizedBox(height: 12),
                LinearProgressIndicator(value: c.updateProgress, color: c.theme.primary),
                const SizedBox(height: 4),
                Text(c.updateStatus, style: const TextStyle(fontSize: 12)),
              ],
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(onPressed: c.updatingApk ? null : c.dismissUpdateDialog, child: const Text('Later')),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: c.theme.primary),
                    onPressed: c.updatingApk
                        ? null
                        : (c.downloadedApk != null ? c.retryInstall : c.downloadAndInstallUpdate),
                    child: Text(
                      c.updatingApk ? 'Downloading...' : (c.downloadedApk != null ? 'Install APK' : 'Update Now'),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
