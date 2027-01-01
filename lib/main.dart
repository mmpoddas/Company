import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'controller.dart';
import 'models.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MishraaApp());
}

const _bgBase = Color(0xFF09090D);
const _bgSurface = Color(0xFF14141C);
const _bgElevated = Color(0xFF1D1D28);
const _textMuted = Color(0xFF94A3B8);
const _borderColor = Color(0x22FFFFFF);

String _fmt(Duration d) {
  final s = d.inSeconds < 0 ? 0 : d.inSeconds;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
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

class _MishraaShell extends StatelessWidget {
  const _MishraaShell({required this.c});
  final MishraaController c;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgBase,
      body: SafeArea(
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
                    if (c.currentTrack != null) _MiniPlayer(c: c),
                    _BottomNav(c: c),
                  ],
                ),
              ),
            ],
            if (c.showUpdateDialog && c.updateInfo != null)
              _UpdateModal(c: c),
            if (c.toast.isNotEmpty)
              Positioned(
                top: 12,
                left: 20,
                right: 20,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: _bgElevated.withValues(alpha: 0.96),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: c.theme.primary.withValues(alpha: 0.5)),
                    ),
                    child: Text(
                      c.toast,
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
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
// SHARED ARTWORK & TRACK ROW
// =========================================================================
class _Artwork extends StatelessWidget {
  const _Artwork({required this.track, required this.size, this.radius = 12});
  final MishraaTrack? track;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final hash = (track?.id ?? 'm').hashCode.abs();
    final colors = [
      const Color(0xFFFF2E63),
      const Color(0xFF9333EA),
      const Color(0xFF1DB954),
      const Color(0xFF06B6D4),
      const Color(0xFFF59E0B),
    ];
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [colors[hash % colors.length], colors[(hash + 1) % colors.length]],
          ),
        ),
        child: (track?.artworkUrl.isNotEmpty == true)
            ? Image.network(
                track!.artworkUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Icon(Icons.music_note_rounded, color: Colors.white70, size: size * 0.45),
              )
            : Icon(Icons.music_note_rounded, color: Colors.white70, size: size * 0.45),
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
      borderRadius: BorderRadius.circular(14),
      onTap: () => c.playTrack(track, newQueue: queue),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: current ? c.theme.primary.withValues(alpha: 0.14) : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            _Artwork(track: track, size: 50, radius: 11),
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
                      color: current ? c.theme.primary : Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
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
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          dl ? 'OFFLINE' : (track.durationSec > 0 ? _fmt(Duration(seconds: track.durationSec)) : 'FULL'),
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: dl ? const Color(0xFF22C55E) : _textMuted,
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
              color: liked ? c.theme.primary : _textMuted,
              onPressed: () => c.toggleLike(track),
            ),
            if (prog != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(value: prog, strokeWidth: 2, color: c.theme.primary),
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
                color: dl ? const Color(0xFF22C55E) : _textMuted,
                onPressed: () => c.downloadTrack(track),
              ),
            IconButton(
              icon: const Icon(Icons.playlist_add_rounded, size: 20, color: _textMuted),
              onPressed: () => _showAddToPlaylistSheet(context, c, track),
            ),
          ],
        ),
      ),
    );
  }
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
  Widget build(BuildContext context) {
    final c = widget.c;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [c.theme.primary.withValues(alpha: 0.25), _bgBase, c.theme.secondary.withValues(alpha: 0.16)],
        ),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Container(
                width: 78,
                height: 78,
                decoration: BoxDecoration(gradient: c.theme.gradient, borderRadius: BorderRadius.circular(24)),
                child: const Icon(Icons.graphic_eq_rounded, color: Colors.white, size: 42),
              ),
              const SizedBox(height: 14),
              const Text('Mishraa', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800)),
              const Text('Flutter • Audio Stream • Offline • DJ Mix', style: TextStyle(color: _textMuted, fontSize: 12)),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: _bgSurface.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: _borderColor),
                ),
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
                                  borderRadius: BorderRadius.circular(10),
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
      ),
    );
  }
}

// =========================================================================
// HOME SCREEN
// =========================================================================
class _HomeScreen extends StatelessWidget {
  const _HomeScreen({required this.c});
  final MishraaController c;

  @override
  Widget build(BuildContext context) {
    final cats = ['All', 'Sinhala', 'Hindi', 'Tamil', 'English', 'Rap/EDM', 'Acoustic'];
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 150),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Mishraa', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800)),
                Text(
                  c.session != null ? 'Hi ${c.session!.displayName} • Cloud Synced ☁' : 'v${AppConstants.versionName} • Full Audio Streaming',
                  style: const TextStyle(color: _textMuted, fontSize: 12),
                ),
              ],
            ),
            IconButton(
              onPressed: () => c.refreshDiscover(c.selectedCategory),
              icon: c.loadingHome
                  ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: c.theme.primary))
                  : const Icon(Icons.refresh_rounded, color: Colors.white),
            ),
          ],
        ),
        if (c.updateInfo != null) ...[
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () => c.checkForUpdate(silent: false),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(gradient: c.theme.gradient, borderRadius: BorderRadius.circular(16)),
              child: Row(
                children: [
                  const Icon(Icons.system_update_rounded, color: Colors.white),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('Update v${c.updateInfo!.versionName} Available — Tap to install!', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: cats.map((cat) {
              final sel = cat == c.selectedCategory;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(cat, style: TextStyle(color: sel ? Colors.white : _textMuted, fontSize: 12)),
                  selected: sel,
                  selectedColor: c.theme.primary,
                  backgroundColor: _bgElevated,
                  onSelected: (_) => c.refreshDiscover(cat),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),
        if (c.discoverTracks.isNotEmpty) ...[
          Text('🔥 ${c.selectedCategory == "All" ? "Sri Lanka & Global" : c.selectedCategory} Trending', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          SizedBox(
            height: 186,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: c.discoverTracks.take(10).length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, i) {
                final t = c.discoverTracks[i];
                return GestureDetector(
                  onTap: () => c.playTrack(t, newQueue: c.discoverTracks),
                  child: SizedBox(
                    width: 132,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Artwork(track: t, size: 132, radius: 18),
                        const SizedBox(height: 6),
                        Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                        Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _textMuted, fontSize: 11)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          const Text('All Tracks • Stream & Download', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          ...c.discoverTracks.map((t) => _TrackRow(c: c, track: t, queue: c.discoverTracks)),
        ] else if (!c.loadingHome)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: Text('Tap Refresh to load trending music.', style: TextStyle(color: _textMuted))),
          ),
      ],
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
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 150),
      children: [
        const Text('Search', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        TextField(
          controller: ctrl,
          textInputAction: TextInputAction.search,
          onSubmitted: c.runSearch,
          decoration: InputDecoration(
            hintText: 'Sinhala, Hindi, English, artists...',
            filled: true,
            fillColor: _bgElevated,
            prefixIcon: Icon(Icons.search_rounded, color: c.theme.primary),
            suffixIcon: c.searching
                ? Padding(
                    padding: const EdgeInsets.all(14),
                    child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: c.theme.primary)),
                  )
                : IconButton(icon: const Icon(Icons.arrow_forward_rounded), onPressed: () => c.runSearch(ctrl.text)),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: 16),
        if (c.searchResults.isEmpty && !c.searching)
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.1,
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
                    gradient: LinearGradient(colors: [e.$2, e.$2.withValues(alpha: 0.55)]),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(e.$1, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                ),
              );
            }).toList(),
          )
        else ...[
          Text('${c.searchResults.length} results', style: const TextStyle(color: _textMuted, fontSize: 12)),
          const SizedBox(height: 6),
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
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 150),
      children: [
        const Text('🎛 Mix Lab', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800)),
        const Text('Dual-Deck DJ Crossfader • Auto-Mix • Speed', style: TextStyle(color: _textMuted, fontSize: 12)),
        const SizedBox(height: 14),
        Row(
          children: [
            _deckCard('DECK A', c.deckATrack, c.isPlaying, c.togglePlayPause),
            const SizedBox(width: 10),
            _deckCard('DECK B', c.deckBTrack, c.deckBPlaying, c.toggleDeckB),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: _bgSurface, borderRadius: BorderRadius.circular(18), border: Border.all(color: _borderColor)),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('A ${((1 - c.crossfader) * 100).round()}%', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  Text('CROSSFADER', style: TextStyle(color: c.theme.primary, fontSize: 11, fontWeight: FontWeight.bold)),
                  Text('B ${(c.crossfader * 100).round()}%', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ],
              ),
              Slider(value: c.crossfader, activeColor: c.theme.primary, onChanged: c.setCrossfader),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: c.theme.primary),
                  onPressed: c.autoMixRunning ? null : c.triggerAutoMix,
                  icon: const Icon(Icons.graphic_eq_rounded, color: Colors.white),
                  label: Text(c.autoMixRunning ? 'Mixing...' : '✨ Auto-Fade Mix', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Text('Speed', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  Expanded(
                    child: Slider(value: c.speed, min: 0.75, max: 1.5, activeColor: c.theme.secondary, onChanged: c.setSpeed),
                  ),
                  Text('${c.speed.toStringAsFixed(2)}x', style: TextStyle(color: c.theme.primary, fontWeight: FontWeight.bold, fontSize: 12)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Text('Load into Deck A / B', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        ...pool.map((t) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: _bgElevated, borderRadius: BorderRadius.circular(12)),
              child: Row(
                children: [
                  _Artwork(track: t, size: 38, radius: 8),
                  const SizedBox(width: 10),
                  Expanded(child: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13))),
                  TextButton(onPressed: () => c.playTrack(t), child: Text('A', style: TextStyle(color: c.theme.primary, fontWeight: FontWeight.bold))),
                  TextButton(onPressed: () => c.loadDeckB(t), child: Text('B', style: TextStyle(color: c.theme.secondary, fontWeight: FontWeight.bold))),
                ],
              ),
            )),
      ],
    );
  }

  Widget _deckCard(String label, MishraaTrack? t, bool playing, VoidCallback onTap) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _bgElevated,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: playing ? c.theme.primary : _borderColor),
        ),
        child: Column(
          children: [
            Text(label, style: TextStyle(color: playing ? c.theme.primary : _textMuted, fontSize: 11, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            _Artwork(track: t, size: 76, radius: 14),
            const SizedBox(height: 6),
            Text(t?.title ?? 'Empty', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: playing ? c.theme.primary : Colors.white12),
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
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 150),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Your Library', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800)),
            IconButton(icon: const Icon(Icons.add_rounded), onPressed: () => _showCreatePlaylistDialog(context, c)),
          ],
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ('liked', 'Liked (${c.likedTracks.length})'),
              ('offline', 'Offline (${offline.length})'),
              ('playlists', 'Playlists (${c.playlists.length})'),
            ].map((e) {
              final sel = section == e.$1;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(e.$2, style: TextStyle(color: sel ? Colors.white : _textMuted, fontSize: 12)),
                  selected: sel,
                  selectedColor: c.theme.primary,
                  backgroundColor: _bgElevated,
                  onSelected: (_) => setState(() => section = e.$1),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        if (section == 'liked') ...[
          if (c.likedTracks.isEmpty) const Text('Tap ♥ on any song to save it here!', style: TextStyle(color: _textMuted)),
          ...c.likedTracks.map((t) => _TrackRow(c: c, track: t, queue: c.likedTracks)),
        ] else if (section == 'offline') ...[
          Text('Offline Storage: ${c.offlineSizeMb.toStringAsFixed(1)} MB', style: const TextStyle(color: _textMuted, fontSize: 12)),
          const SizedBox(height: 6),
          if (offline.isEmpty) const Text('Tap ⬇ on any song to download offline!', style: TextStyle(color: _textMuted)),
          ...offline.map((t) => _TrackRow(c: c, track: t, queue: offline, showDeleteOffline: true)),
        ] else ...[
          if (c.playlists.isEmpty)
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: c.theme.primary),
              onPressed: () => _showCreatePlaylistDialog(context, c),
              child: const Text('+ Create First Playlist', style: TextStyle(color: Colors.white)),
            ),
          ...c.playlists.map((p) {
            final tracks = c.tracksForIds(p.trackIds);
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(vertical: 4),
              leading: Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(gradient: c.theme.gradient, borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.queue_music_rounded, color: Colors.white),
              ),
              title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('${p.trackIds.length} songs', style: const TextStyle(color: _textMuted, fontSize: 12)),
              trailing: IconButton(icon: const Icon(Icons.delete_outline_rounded), onPressed: () => c.deletePlaylist(p.id)),
              onTap: () {
                if (tracks.isNotEmpty) c.playTrack(tracks.first, newQueue: tracks);
              },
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
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 150),
      children: [
        const Text('Profile & Settings', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: _bgElevated, borderRadius: BorderRadius.circular(20), border: Border.all(color: _borderColor)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: c.theme.primary,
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
              const SizedBox(height: 10),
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
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: _bgSurface, borderRadius: BorderRadius.circular(20), border: Border.all(color: _borderColor)),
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
                          borderRadius: BorderRadius.circular(12),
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
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: _bgSurface, borderRadius: BorderRadius.circular(20), border: Border.all(color: _borderColor)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('🚀 App Updates (GitHub Auto-Updater)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(height: 4),
              const Text('Installed: v${AppConstants.versionName} (Build ${AppConstants.versionCode}) • Flutter/Dart', style: TextStyle(color: _textMuted, fontSize: 12)),
              Text(
                hasKey ? 'Discovery: Official YouTube Data API v3 + explode fallback' : 'Audio engine: youtube_explode_dart + just_audio',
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
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: _bgSurface, borderRadius: BorderRadius.circular(20), border: Border.all(color: _borderColor)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('🔑 YouTube Data API v3 Key (Local Only)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(height: 4),
              const Text(
                'Stored ONLY on your phone (never sent to GitHub or Firestore). When set, Mishraa uses Official YouTube Data API v3 for ultra-fast LK Trending & Search (with automatic youtube_explode_dart fallback).',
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
// FLOATING MINI-PLAYER & NOW PLAYING SHEET
// =========================================================================
class _MiniPlayer extends StatelessWidget {
  const _MiniPlayer({required this.c});
  final MishraaController c;

  @override
  Widget build(BuildContext context) {
    final t = c.currentTrack!;
    final durMs = math.max(1, c.duration.inMilliseconds);
    final pct = (c.position.inMilliseconds / durMs).clamp(0.0, 1.0);
    return GestureDetector(
      onTap: () => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => ListenableBuilder(listenable: c, builder: (_, _) => _NowPlayingSheet(c: c)),
      ),
      child: Container(
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 6),
        decoration: BoxDecoration(
          color: _bgElevated.withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  _Artwork(track: t, size: 42, radius: 10),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _textMuted, fontSize: 11)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(c.isLiked(t.id) ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: 20),
                    color: c.isLiked(t.id) ? c.theme.primary : Colors.white70,
                    onPressed: () => c.toggleLike(t),
                  ),
                  GestureDetector(
                    onTap: c.togglePlayPause,
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(gradient: c.theme.gradient, shape: BoxShape.circle),
                      child: c.buffering
                          ? const Padding(padding: EdgeInsets.all(10), child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : Icon(c.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
            ClipRRect(
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(18)),
              child: LinearProgressIndicator(
                value: pct,
                minHeight: 2.5,
                backgroundColor: Colors.white12,
                color: c.theme.primary,
              ),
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
    final dl = c.isDownloaded(t.id);

    return Container(
      height: MediaQuery.of(context).size.height * 0.94,
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [c.theme.primary.withValues(alpha: 0.35), _bgBase, _bgBase],
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30), onPressed: () => Navigator.pop(context)),
              Column(
                children: [
                  const Text('NOW PLAYING', style: TextStyle(color: _textMuted, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 2)),
                  Text(dl ? 'Offline Vault' : 'Mishraa Full Audio', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                ],
              ),
              IconButton(
                icon: Icon(dl ? Icons.download_done_rounded : Icons.download_rounded, color: dl ? const Color(0xFF22C55E) : Colors.white),
                onPressed: () => c.downloadTrack(t),
              ),
            ],
          ),
          _Artwork(track: t, size: 265, radius: 28),
          Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
                        Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _textMuted, fontSize: 14)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(c.isLiked(t.id) ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: 28),
                    color: c.isLiked(t.id) ? c.theme.primary : Colors.white,
                    onPressed: () => c.toggleLike(t),
                  ),
                ],
              ),
              Slider(
                value: posMs.toDouble(),
                min: 0,
                max: durMs.toDouble(),
                activeColor: c.theme.primary,
                onChanged: (v) => c.seekTo(Duration(milliseconds: v.round())),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(_fmt(c.position), style: const TextStyle(color: _textMuted, fontSize: 11)),
                  Text(_fmt(c.duration), style: const TextStyle(color: _textMuted, fontSize: 11)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(icon: const Icon(Icons.shuffle_rounded), color: c.shuffle ? c.theme.primary : _textMuted, onPressed: c.toggleShuffle),
                  IconButton(icon: const Icon(Icons.skip_previous_rounded, size: 36), onPressed: c.playPrev),
                  GestureDetector(
                    onTap: c.togglePlayPause,
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(gradient: c.theme.gradient, shape: BoxShape.circle),
                      child: c.buffering
                          ? const Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                          : Icon(c.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 38),
                    ),
                  ),
                  IconButton(icon: const Icon(Icons.skip_next_rounded, size: 36), onPressed: c.playNext),
                  IconButton(
                    icon: Icon(c.repeatMode == RepeatOption.one ? Icons.repeat_one_rounded : Icons.repeat_rounded),
                    color: c.repeatMode != RepeatOption.off ? c.theme.primary : _textMuted,
                    onPressed: c.cycleRepeat,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  TextButton.icon(
                    onPressed: () {
                      c.loadLyrics();
                      showDialog(
                        context: context,
                        builder: (ctx) => ListenableBuilder(
                          listenable: c,
                          builder: (_, _) => AlertDialog(
                            backgroundColor: _bgElevated,
                            title: Text('Lyrics — ${t.title}', maxLines: 1, overflow: TextOverflow.ellipsis),
                            content: SizedBox(
                              height: 280,
                              width: double.maxFinite,
                              child: c.lyricsLoading
                                  ? const Center(child: CircularProgressIndicator())
                                  : SingleChildScrollView(child: Text(c.lyricsText, style: const TextStyle(height: 1.6))),
                            ),
                            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.lyrics_rounded, color: Colors.white70, size: 18),
                    label: const Text('Lyrics', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      c.selectTab(2);
                    },
                    icon: const Icon(Icons.tune_rounded, color: Colors.white70, size: 18),
                    label: const Text('Mix', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (ctx) => SimpleDialog(
                          backgroundColor: _bgElevated,
                          title: const Text('Sleep Timer'),
                          children: [0, 10, 20, 30, 60]
                              .map((m) => SimpleDialogOption(
                                    onPressed: () {
                                      c.setSleepTimer(m);
                                      Navigator.pop(ctx);
                                    },
                                    child: Text(m == 0 ? 'Off' : '$m minutes'),
                                  ))
                              .toList(),
                        ),
                      );
                    },
                    icon: Icon(Icons.bedtime_rounded, color: c.sleepMinutesLeft > 0 ? c.theme.primary : Colors.white70, size: 18),
                    label: Text(c.sleepMinutesLeft > 0 ? '${c.sleepMinutesLeft}m' : 'Sleep', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.c});
  final MishraaController c;

  @override
  Widget build(BuildContext context) {
    final items = [
      (Icons.home_rounded, 'Home'),
      (Icons.search_rounded, 'Search'),
      (Icons.graphic_eq_rounded, 'Mix'),
      (Icons.library_music_rounded, 'Library'),
      (Icons.person_rounded, 'Profile'),
    ];
    return Container(
      height: 64,
      decoration: const BoxDecoration(
        color: _bgSurface,
        border: Border(top: BorderSide(color: _borderColor)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: List.generate(items.length, (i) {
          final sel = c.selectedTab == i;
          return GestureDetector(
            onTap: () => c.selectTab(i),
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(items[i].$1, color: sel ? c.theme.primary : _textMuted, size: 22),
                  Text(
                    items[i].$2,
                    style: TextStyle(fontSize: 10, fontWeight: sel ? FontWeight.bold : FontWeight.w500, color: sel ? c.theme.primary : _textMuted),
                  ),
                ],
              ),
            ),
          );
        }),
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
        child: Container(
          margin: const EdgeInsets.all(24),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: _bgElevated,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: c.theme.primary.withValues(alpha: 0.5)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('New Update Ready! 🚀', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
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
