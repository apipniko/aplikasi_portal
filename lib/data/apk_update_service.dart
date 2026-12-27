import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

const apkUpdateManifestUrl = String.fromEnvironment('APK_UPDATE_MANIFEST_URL');

class ApkUpdateInfo {
  const ApkUpdateInfo({
    required this.versionCode,
    required this.versionName,
    required this.apkUrl,
    required this.sha256,
    required this.notes,
  });
  final int versionCode;
  final String versionName, sha256, notes;
  final Uri apkUrl;

  factory ApkUpdateInfo.fromJson(Map<String, dynamic> json) {
    final version = json['versionCode'];
    final url = Uri.tryParse(json['apkUrl'] as String? ?? '');
    final hash = json['sha256'] as String? ?? '';
    if (version is! int ||
        version < 1 ||
        url == null ||
        url.scheme != 'https' ||
        !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(hash)) {
      throw const FormatException('Manifest update tidak valid.');
    }
    return ApkUpdateInfo(
      versionCode: version,
      versionName: json['versionName'] as String? ?? '$version',
      apkUrl: url,
      sha256: hash.toLowerCase(),
      notes: json['notes'] as String? ?? 'Pembaruan tersedia.',
    );
  }
}

class ApkUpdateService {
  const ApkUpdateService({this.manifestUrl = apkUpdateManifestUrl});
  final String manifestUrl;

  Future<ApkUpdateInfo?> checkForUpdate(int currentVersionCode) async {
    final uri = Uri.tryParse(manifestUrl);
    if (uri == null || uri.scheme != 'https') {
      throw const FormatException(
        'URL manifest update HTTPS belum dikonfigurasi.',
      );
    }
    final response = await http.get(uri).timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw Exception('Manifest update gagal dimuat (${response.statusCode}).');
    }
    final body = jsonDecode(response.body);
    if (body is! Map<String, dynamic>) {
      throw const FormatException('Format manifest update tidak valid.');
    }
    final update = ApkUpdateInfo.fromJson(body);
    return update.versionCode > currentVersionCode ? update : null;
  }

  Future<void> downloadAndInstall(
    ApkUpdateInfo update, {
    required int currentVersionCode,
  }) async {
    if (update.versionCode <= currentVersionCode) {
      throw const FormatException('Versi APK baru harus lebih tinggi.');
    }
    if (defaultTargetPlatform != TargetPlatform.android) {
      throw UnsupportedError('Installer APK hanya tersedia di Android.');
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/madani-update-${update.versionCode}.apk');
    final client = http.Client();
    try {
      final response = await client.send(http.Request('GET', update.apkUrl));
      if (response.statusCode != 200) {
        throw Exception('Unduh APK gagal (${response.statusCode}).');
      }
      final sink = file.openWrite();
      final hashEvents = <Digest>[];
      final hashSink = _DigestSink(hashEvents);
      final converter = sha256.startChunkedConversion(hashSink);
      var size = 0;
      await for (final chunk in response.stream) {
        size += chunk.length;
        if (size > 250 * 1024 * 1024) {
          throw const FormatException('APK lebih besar dari 250 MiB.');
        }
        converter.add(chunk);
        sink.add(chunk);
      }
      converter.close();
      await sink.close();
      if (hashEvents.single.toString() != update.sha256) {
        throw const FormatException('Checksum APK tidak cocok.');
      }
      final package = await PackageInfo.fromPlatform();
      if (package.packageName != 'com.example.apk_sd_muh_tamantirto') {
        throw const FormatException('Package ID APK tidak cocok.');
      }
      final result = await OpenFilex.open(
        file.path,
        type: 'application/vnd.android.package-archive',
      );
      if (result.type != ResultType.done) {
        throw Exception(result.message);
      }
    } catch (_) {
      if (await file.exists()) await file.delete();
      rethrow;
    } finally {
      client.close();
    }
  }
}

class _DigestSink implements Sink<Digest> {
  _DigestSink(this.events);
  final List<Digest> events;
  @override
  void add(Digest value) => events.add(value);
  @override
  void close() {}
}
