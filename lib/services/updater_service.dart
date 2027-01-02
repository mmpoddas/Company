import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../models.dart';

class UpdaterService {
  static const _channel = MethodChannel('com.mishraa.app/installer');

  String _norm(String raw) => raw.trim().replaceFirst(RegExp(r'^[vV]'), '').split('-').first.trim();

  List<int> _parts(String raw) {
    final segs = _norm(raw).split('.').map((p) => int.tryParse(p.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0).toList();
    return [segs.isNotEmpty ? segs[0] : 0, segs.length > 1 ? segs[1] : 0, segs.length > 2 ? segs[2] : 0];
  }

  int _compareSemver(String a, String b) {
    final pa = _parts(a);
    final pb = _parts(b);
    for (var i = 0; i < 3; i++) {
      if (pa[i] != pb[i]) return pa[i].compareTo(pb[i]);
    }
    return 0;
  }

  int _toCode(String ver) {
    final p = _parts(ver);
    return p[0] * 10000 + p[1] * 100 + p[2];
  }

  Future<UpdateInfo?> checkForUpdate() async {
    final candidates = <UpdateInfo>[];

    String primaryAbi = '';
    try {
      primaryAbi = (await _channel.invokeMethod<String>('getPrimaryAbi'))?.toLowerCase() ?? '';
    } catch (_) {}
    final wantsArm32 = primaryAbi.contains('armeabi') && !primaryAbi.contains('arm64');

    // 1. GitHub Releases API
    try {
      final resp = await http.get(
        Uri.parse(AppConstants.releasesApiUrl),
        headers: {'Accept': 'application/vnd.github+json', 'User-Agent': 'Mishraa/${AppConstants.versionName}'},
      ).timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        final obj = jsonDecode(resp.body) as Map<String, dynamic>;
        final tag = _norm((obj['tag_name'] ?? '').toString());
        final assets = (obj['assets'] as List?) ?? const [];
        String apkUrl = '';
        String fallbackUrl = '';
        for (final a in assets) {
          final name = (a['name'] ?? '').toString().toLowerCase();
          if (!name.endsWith('.apk')) continue;
          final url = (a['browser_download_url'] ?? '').toString();
          if (fallbackUrl.isEmpty) fallbackUrl = url;
          final isArm32Asset = name.contains('armeabi') || name.contains('arm32');
          if (wantsArm32 && isArm32Asset) {
            apkUrl = url;
            break;
          }
          if (!wantsArm32 && !isArm32Asset) {
            apkUrl = url;
            break;
          }
        }
        if (apkUrl.isEmpty) apkUrl = fallbackUrl;
        if (tag.isNotEmpty && apkUrl.isNotEmpty) {
          candidates.add(UpdateInfo(
            versionCode: _toCode(tag),
            versionName: tag,
            apkUrl: apkUrl,
            notes: (obj['body'] ?? 'New Mishraa update!').toString(),
            publishedAt: (obj['published_at'] ?? '').toString().split('T').first,
          ));
        }
      }
    } catch (_) {}

    // 2. GitHub Pages version.json
    try {
      final resp = await http.get(
        Uri.parse('${AppConstants.versionJsonUrl}?t=${DateTime.now().millisecondsSinceEpoch}'),
      ).timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        final obj = jsonDecode(resp.body) as Map<String, dynamic>;
        final ver = _norm((obj['versionName'] ?? '').toString());
        final apkUrl = (obj['apkUrl'] ?? '').toString();
        if (ver.isNotEmpty && apkUrl.isNotEmpty) {
          candidates.add(UpdateInfo(
            versionCode: (obj['versionCode'] is int) ? obj['versionCode'] as int : _toCode(ver),
            versionName: ver,
            apkUrl: apkUrl,
            notes: (obj['notes'] ?? 'New Mishraa update!').toString(),
            publishedAt: (obj['publishedAt'] ?? '').toString(),
          ));
        }
      }
    } catch (_) {}

    final newer = candidates
        .where((c) => _compareSemver(c.versionName, AppConstants.versionName) > 0)
        .toList();
    if (newer.isEmpty) return null;
    newer.sort((a, b) => _compareSemver(b.versionName, a.versionName));
    return newer.first;
  }

  Future<File> downloadApk({
    required String url,
    required void Function(double pct, double dlMb, double totalMb) onProgress,
  }) async {
    final extDir = await getExternalStorageDirectory();
    final targetDir = Directory('${(extDir ?? await getTemporaryDirectory()).path}/Download');
    if (!await targetDir.exists()) await targetDir.create(recursive: true);
    final file = File('${targetDir.path}/mishraa-update.apk');
    if (await file.exists()) await file.delete();

    final client = http.Client();
    try {
      final req = http.Request('GET', Uri.parse(url));
      final resp = await client.send(req);
      if (resp.statusCode != 200) throw Exception('APK download HTTP ${resp.statusCode}');
      final total = resp.contentLength ?? 0;
      var copied = 0;
      final sink = file.openWrite();
      await for (final chunk in resp.stream) {
        sink.add(chunk);
        copied += chunk.length;
        final pct = total > 0 ? (copied / total).clamp(0.0, 1.0) : 0.0;
        onProgress(pct, copied / (1024 * 1024), total > 0 ? total / (1024 * 1024) : 0);
      }
      await sink.flush();
      await sink.close();
    } finally {
      client.close();
    }
    if (await file.length() < 500000) {
      throw Exception('Downloaded APK looks incomplete. Try again.');
    }
    return file;
  }

  Future<bool> installApk(File apk) async {
    final ok = await _channel.invokeMethod<bool>('installApk', {'path': apk.path});
    return ok == true;
  }
}
