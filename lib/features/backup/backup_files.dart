import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// A larger file is not opened, so it is not saved either. With photos of about
/// 300 KB this is some 250 receipts. Also in MainActivity.kt.
const maxBackupBytes = 100 * 1024 * 1024;

/// The backup would not open again.
class BackupTooLargeException implements Exception {
  const BackupTooLargeException();
}

/// Lets the user choose where a backup goes, with the phone's own file picker.
/// The other half is in MainActivity.kt.
class BackupFiles {
  const BackupFiles({this._cache = getTemporaryDirectory});

  static const _channel = MethodChannel('com.warren.sigacompanion/files');

  /// Where a copy is kept until the user has picked a place.
  final Future<Directory> Function() _cache;

  /// False if the user changed their mind.
  Future<bool> save(String name, String text) async {
    final copy = File('${(await _cache()).path}/backup-to-save.json');
    try {
      await copy.writeAsString(text);
      if (await copy.length() > maxBackupBytes) {
        throw const BackupTooLargeException();
      }
      return await _channel.invokeMethod<bool>('save', {
            'name': name,
            'path': copy.path,
          }) ??
          false;
    } finally {
      if (await copy.exists()) await copy.delete();
    }
  }

  /// What is in the file the user picks. Null if they changed their mind.
  Future<String?> open() async {
    final path = await _channel.invokeMethod<String>('open');
    if (path == null) return null;
    final copy = File(path);
    try {
      // Any file can be picked, also one that is not text.
      return utf8.decode(await copy.readAsBytes(), allowMalformed: true);
    } finally {
      if (await copy.exists()) await copy.delete();
    }
  }
}
