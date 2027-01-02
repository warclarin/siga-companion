import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:path_provider/path_provider.dart';

import 'models/new_id.dart';

final _plainName = RegExp(r'^[A-Za-z0-9_-]{1,80}\.jpg$');

/// Whether [name] could be a photo of the [ReceiptStore]. It never leads to
/// another folder.
bool isReceiptName(String name) => _plainName.hasMatch(name);

/// Keeps photos of bills, receipts and accounts in the app's own files, where
/// other apps cannot see them. A photo never changes: another one gets another name.
class ReceiptStore {
  const ReceiptStore({this._home = getApplicationSupportDirectory});

  final Future<Directory> Function() _home;

  /// Android's own backup leaves this folder out. See backup_rules.xml.
  Future<Directory> _folder() async =>
      Directory('${(await _home()).path}/receipts').create(recursive: true);

  Future<File> _file(String name) async =>
      File('${(await _folder()).path}/$name');

  /// Keeps a copy of the photo at [path] and returns its name.
  Future<String> add(String path) async =>
      write(await File(path).readAsBytes());

  Future<String> write(Uint8List photo) async {
    final name = '${newId()}.jpg';
    final file = await _file(name);
    try {
      await file.writeAsBytes(photo, flush: true);
    } catch (_) {
      await delete(name);
      rethrow;
    }
    return name;
  }

  /// Null if the photo is gone or cannot be read.
  Future<Uint8List?> read(String name) async {
    if (!isReceiptName(name)) return null;
    try {
      return await (await _file(name)).readAsBytes();
    } on FileSystemException {
      return null;
    }
  }

  /// The photos with these [names] that are still there.
  Future<Map<String, Uint8List>> readAll(Set<String> names) async => {
    for (final name in names) name: ?await read(name),
  };

  /// A photo that stays behind takes some space, but does no harm. The next
  /// [keepOnly] tries again.
  Future<void> delete(String name) async {
    if (!isReceiptName(name)) return;
    try {
      final file = await _file(name);
      if (await file.exists()) await file.delete();
    } on FileSystemException catch (error) {
      debugPrint('Could not delete a receipt: $error');
    }
  }

  /// Deletes every photo that is not in [names].
  Future<void> keepOnly(Set<String> names) async {
    await for (final file in (await _folder()).list()) {
      final name = file.uri.pathSegments.last;
      if (!names.contains(name)) await delete(name);
    }
  }
}
