import 'dart:math';

final _random = Random();

/// An id that is unique on this device.
String newId() =>
    '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-'
    '${_random.nextInt(1 << 32).toRadixString(36)}';
