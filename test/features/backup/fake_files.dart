import 'package:flutter/services.dart';
import 'package:siga_companion/features/backup/backup_files.dart';

/// A phone whose user picks the file [text].
class FakeFiles implements BackupFiles {
  FakeFiles([this.text]);

  String? text;
  String? name;
  bool cancelled = false;
  bool fails = false;
  bool tooLarge = false;

  @override
  Future<bool> save(String name, String text) async {
    if (fails) throw PlatformException(code: 'failed');
    if (tooLarge) throw const BackupTooLargeException();
    if (cancelled) return false;
    this.name = name;
    this.text = text;
    return true;
  }

  @override
  Future<String?> open() async {
    if (fails) throw PlatformException(code: 'failed');
    return cancelled ? null : text;
  }
}
