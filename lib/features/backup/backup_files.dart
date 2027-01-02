import 'package:flutter/services.dart';

/// Lets the user choose where a backup goes, with the phone's own file picker.
/// The other half is in MainActivity.kt.
class BackupFiles {
  const BackupFiles();

  static const _channel = MethodChannel('com.warren.sigacompanion/files');

  /// False if the user changed their mind.
  Future<bool> save(String name, String text) async =>
      await _channel.invokeMethod<bool>('save', {'name': name, 'text': text}) ??
      false;

  /// What is in the file the user picks. Null if they changed their mind.
  Future<String?> open() => _channel.invokeMethod<String>('open');
}
