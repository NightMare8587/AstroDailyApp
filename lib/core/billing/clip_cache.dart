import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Keeps the paywall's clip on the phone, so it is not fetched again on every visit. A new clip has a new address
/// (the server puts a fingerprint of the file in it), which is downloaded afresh and replaces the old one.
class ClipCache {
  ClipCache({Future<Directory> Function()? directory, http.Client Function()? client})
      : _directory = directory ?? getApplicationCacheDirectory,
        _client = client ?? http.Client.new;

  final Future<Directory> Function() _directory;
  final http.Client Function() _client;
  final _saving = <Uri, Future<void>>{};

  Future<File> _fileFor(Uri url) async {
    // FNV-1a of the whole address: a short file name that is the same after a restart.
    var hash = 0x811c9dc5;
    for (final unit in url.toString().codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
    }
    final root = await _directory();
    return File('${root.path}/paywall_clip/${hash.toRadixString(16)}.mp4');
  }

  /// The saved copy of [url], or null when there is none.
  Future<File?> saved(Uri url) async {
    try {
      final file = await _fileFor(url);
      return await file.exists() ? file : null;
    } catch (_) {
      return null;
    }
  }

  /// Downloads [url] unless it is already here. Never throws: without a copy the clip is streamed.
  Future<void> save(Uri url) => _saving[url] ??= _save(url).whenComplete(() {
        _saving.remove(url); // in braces: returning the removed future would make it wait for itself
      });

  Future<void> _save(Uri url) async {
    final client = _client();
    try {
      final file = await _fileFor(url);
      if (await file.exists()) return;
      final response = await client.send(http.Request('GET', url)).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) return;
      await file.parent.create(recursive: true);
      // Written aside and renamed once whole, so a half download is never played.
      final part = File('${file.path}.part');
      await response.stream.timeout(const Duration(seconds: 15)).pipe(part.openWrite());
      final expected = response.contentLength;
      if (expected != null && await part.length() != expected) {
        await part.delete();
        return;
      }
      await part.rename(file.path);
      await for (final other in file.parent.list()) {
        if (other.path != file.path) await other.delete(); // older clips and half downloads
      }
    } catch (_) {
      // Offline or out of space: try again the next time.
    } finally {
      client.close();
    }
  }

  Future<void> remove(Uri url) async {
    try {
      await (await _fileFor(url)).delete();
    } catch (_) {}
  }
}

/// Null where there is no place to keep it (web, tests): the clip is then streamed.
final clipCacheProvider = Provider<ClipCache?>((ref) => !kIsWeb && (Platform.isAndroid || Platform.isIOS) ? ClipCache() : null);
