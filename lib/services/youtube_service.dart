import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../models.dart';

/// Powered by youtube_explode_dart (Dart/Flutter) for search, discovery & audio stream lookup,
/// plus free LRCLIB lyrics lookup.
class MishraaYouTubeService {
  final YoutubeExplode _yt = YoutubeExplode();
  final Map<String, ({String url, DateTime expiresAt})> _urlCache = {};

  Future<List<MishraaTrack>> discoverByCategory(String category, {int limit = 18}) {
    final query = switch (category) {
      'Sinhala' => 'new sinhala songs 2026 trending',
      'Hindi' => 'latest hindi bollywood songs 2026',
      'Tamil' => 'new tamil hit songs 2026',
      'English' => 'new english pop hits 2026',
      'Rap/EDM' => 'trending rap edm bass songs 2026',
      'Acoustic' => 'sinhala unplugged acoustic songs',
      _ => 'trending songs sri lanka 2026',
    };
    return searchSongs(query, limit: limit);
  }

  Future<List<MishraaTrack>> searchSongs(String query, {int limit = 20}) async {
    final clean = query.trim();
    if (clean.isEmpty) return const [];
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
    // Prefer MP4/M4A for best Android compatibility & smooth seeking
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
