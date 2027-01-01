import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models.dart';

/// Official free public Audius MP3 streaming & search service (HTTP 206 audio/mpeg, no API key needed).
class AudiusService {
  static const String _base = 'https://discoveryprovider.audius.co/v1';
  static const String _appName = 'mishraa';

  String _pickArtwork(Map<String, dynamic>? artwork) {
    if (artwork == null) return '';
    return (artwork['480x480'] ?? artwork['1000x1000'] ?? artwork['150x150'] ?? '').toString();
  }

  String streamUrlFor(String trackId) =>
      '$_base/tracks/${Uri.encodeComponent(trackId)}/stream?app_name=$_appName';

  List<MishraaTrack> _mapTracks(List<dynamic> items) {
    final out = <MishraaTrack>[];
    for (final raw in items) {
      if (raw is! Map) continue;
      final item = Map<String, dynamic>.from(raw);
      final id = (item['id'] ?? '').toString();
      if (id.isEmpty) continue;
      final user = item['user'] is Map ? Map<String, dynamic>.from(item['user'] as Map) : <String, dynamic>{};
      final dur = (item['duration'] as num?)?.toInt() ?? 0;
      out.add(
        MishraaTrack(
          id: 'aud_$id',
          title: (item['title'] ?? 'Untitled').toString(),
          artist: (user['name'] ?? user['handle'] ?? 'Audius Artist').toString(),
          album: 'Audius HD MP3',
          genre: (item['genre'] ?? 'MP3').toString(),
          source: 'audius',
          streamRef: id,
          artworkUrl: _pickArtwork(
            item['artwork'] is Map ? Map<String, dynamic>.from(item['artwork'] as Map) : null,
          ),
          durationSec: dur,
          downloadable: true,
        ),
      );
    }
    return out;
  }

  Future<List<MishraaTrack>> fetchTrending({int limit = 18}) async {
    final uri = Uri.parse('$_base/tracks/trending?limit=$limit&app_name=$_appName');
    final resp = await http.get(uri).timeout(const Duration(seconds: 10));
    if (resp.statusCode != 200) {
      throw Exception('Audius HTTP ${resp.statusCode}');
    }
    final data = (jsonDecode(resp.body)['data'] as List?) ?? const [];
    return _mapTracks(data);
  }

  Future<List<MishraaTrack>> searchTracks(String query, {int limit = 18}) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    final uri = Uri.parse(
      '$_base/tracks/search?query=${Uri.encodeQueryComponent(q)}&limit=$limit&app_name=$_appName',
    );
    final resp = await http.get(uri).timeout(const Duration(seconds: 10));
    if (resp.statusCode != 200) {
      throw Exception('Audius search HTTP ${resp.statusCode}');
    }
    final data = (jsonDecode(resp.body)['data'] as List?) ?? const [];
    return _mapTracks(data);
  }

  Future<File> downloadMp3({
    required String trackId,
    required File destination,
    required void Function(double progress) onProgress,
  }) async {
    final tmp = File('${destination.path}.part');
    if (await tmp.exists()) await tmp.delete();
    final client = http.Client();
    final sink = tmp.openWrite();
    var received = 0;
    try {
      final req = http.Request('GET', Uri.parse(streamUrlFor(trackId)));
      final resp = await client.send(req).timeout(const Duration(seconds: 25));
      if (resp.statusCode != 200 && resp.statusCode != 206) {
        throw Exception('Audius download HTTP ${resp.statusCode}');
      }
      final total = resp.contentLength ?? 0;
      await for (final chunk in resp.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) {
          onProgress((received / total).clamp(0.0, 1.0));
        }
      }
      await sink.flush();
    } finally {
      await sink.close();
      client.close();
    }
    if (await destination.exists()) await destination.delete();
    await tmp.rename(destination.path);
    onProgress(1.0);
    return destination;
  }
}
