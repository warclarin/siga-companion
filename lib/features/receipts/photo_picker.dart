import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

final _uuid = RegExp(r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$');

/// Gets a photo from the phone's own camera app or gallery, so the app needs no
/// permission for either. Every photo is a copy in the app's cache. Whoever asks
/// for one calls [discard] when done with it.
class PhotoPicker {
  PhotoPicker({this._cache = getTemporaryDirectory});

  final Future<Directory> Function() _cache;
  final _picker = ImagePicker();
  String? _lost;

  /// The path of the photo. Null if the user changed their mind. Reading text
  /// [forScan] takes a larger one than keeping it for years.
  Future<String?> pick({required bool camera, bool forScan = false}) async {
    final size = forScan ? 2600.0 : 1600.0;
    final photo = await _picker.pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: size,
      maxHeight: size,
      imageQuality: forScan ? 90 : 75,
      requestFullMetadata: false,
    );
    return photo?.path;
  }

  /// A photo that was taken while Android had closed the app to free memory.
  /// Asking again gives the same one, until it is discarded.
  Future<String?> lost() async {
    try {
      final data = await _picker.retrieveLostData();
      _lost = data.file?.path ?? _lost;
    } catch (error) {
      // Only Android loses photos.
      debugPrint('No lost photo: $error');
    }
    return _lost;
  }

  Future<void> discard(String path) async {
    if (path == _lost) _lost = null;
    try {
      await File(path).delete();
      await _deleteOriginals();
    } on FileSystemException catch (error) {
      // It is in the cache, which Android clears when it needs the space.
      debugPrint('Could not delete a photo: $error');
    }
  }

  /// image_picker leaves a full-size copy of each gallery photo in a folder of
  /// its own.
  Future<void> _deleteOriginals() async {
    await for (final folder in (await _cache()).list()) {
      final name = folder.path.split(RegExp(r'[/\\]')).last;
      if (folder is Directory &&
          _uuid.hasMatch(name) &&
          !(_lost ?? '').contains(name)) {
        await folder.delete(recursive: true);
      }
    }
  }
}
