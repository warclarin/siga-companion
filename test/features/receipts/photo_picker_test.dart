import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:siga_companion/features/receipts/photo_picker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a used photo leaves nothing behind in the cache', () async {
    final cache = Directory.systemTemp.createTempSync('photos_test');
    addTearDown(() => cache.deleteSync(recursive: true));
    final photo = File('${cache.path}/scaled_IMG.jpg')..createSync();
    // What image_picker leaves of a gallery photo.
    File('${cache.path}/0f8fad5b-d9cb-469f-a165-70867728950e/IMG.jpg')
        .createSync(recursive: true);
    final other = File('${cache.path}/other/file')..createSync(recursive: true);

    await PhotoPicker(cache: () async => cache).discard(photo.path);
    expect(
      cache.listSync(recursive: true).whereType<File>().single.path,
      contains('file'),
    );
    expect(other.existsSync(), isTrue);
  });
}
