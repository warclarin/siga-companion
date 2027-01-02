import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

final _uuid = RegExp(r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$');

/// What a photo is for, which decides how large it has to be. Reading text takes
/// a larger one than keeping it for years.
enum PhotoUse {
  scan(2600, 90),
  receipt(1600, 75),
  account(512, 80);

  const PhotoUse(this.size, this.quality);

  /// The most pixels along each side.
  final double size;
  final int quality;
}

/// Gets a photo from the phone's own camera app or gallery, so the app needs no
/// permission for either. Every photo is a copy in the app's cache. Whoever asks
/// for one calls [discard] when done with it.
class PhotoPicker {
  PhotoPicker({this._cache = getTemporaryDirectory});

  final Future<Directory> Function() _cache;
  final _picker = ImagePicker();
  String? _lost;

  /// The path of the photo. Null if the user changed their mind.
  Future<String?> pick({required bool camera, required PhotoUse use}) async {
    final photo = await _picker.pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: use.size,
      maxHeight: use.size,
      imageQuality: use.quality,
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
