import 'dart:convert';
import 'dart:typed_data';

import 'models/bill.dart';
import 'models/saved_account.dart';
import 'receipt_store.dart';

/// Every account, bill and photo, as kept in a file the user saves.
class Backup {
  const Backup({
    required this.accounts,
    required this.bills,
    required this.savedAt,
    this.photos = const {},
  });

  /// Throws [FormatException] unless all of [text] can be used. Restoring only
  /// a part would lose the rest without a word.
  factory Backup.decode(String text) {
    try {
      // Some editors put this mark in front.
      final json = jsonDecode(text.replaceFirst('\uFEFF', ''));
      return switch (json) {
        {
          'app': _app,
          'version': final int version,
          'savedAt': final String savedAt,
          'accounts': final List<dynamic> accounts,
          'bills': final List<dynamic> bills,
        } =>
          version > _version
                ? throw const NewerBackupException()
                : _read(
                    accounts,
                    bills,
                    DateTime.parse(savedAt),
                    // Version 1 had no photos.
                    version == 1 ? const <String, dynamic>{} : json['photos'],
                  )
            .._check(),
        _ => throw const FormatException('Not a backup of this app.'),
      };
    } on TypeError {
      throw const FormatException('Something in the backup is damaged.');
    }
  }

  static const _app = 'siga_companion';

  /// When the format changes, raise this and convert older files in [decode].
  static const _version = 2;

  final List<SavedAccount> accounts;
  final List<Bill> bills;
  final DateTime savedAt;

  /// By the name that [Bill.receipt] or [SavedAccount.photo] has.
  final Map<String, Uint8List> photos;

  String encode() {
    final ids = {for (final account in accounts) account.id};
    final used = {
      for (final account in accounts) account.photo,
      for (final bill in bills)
        if (ids.contains(bill.accountId)) bill.receipt,
    };
    final text = const JsonEncoder.withIndent('  ').convert({
      'app': _app,
      'version': _version,
      'savedAt': savedAt.toIso8601String(),
      'accounts': [for (final account in accounts) account.toJson()],
      'bills': [
        for (final bill in bills)
          // One without an account is never shown.
          if (ids.contains(bill.accountId)) bill.toJson(),
      ],
      'photos': const <String, Object>{},
    });
    if (photos.isEmpty) return text;
    // Photos make up nearly all of a large backup. Text without special
    // characters takes half the memory, so those are written as codes.
    final all = StringBuffer(
      text
          .substring(0, text.lastIndexOf('{}'))
          .replaceAllMapped(
            RegExp('[^\x00-\x7F]'),
            (match) => _code(match[0]!),
          ),
    )..write('{');
    var separator = '';
    for (final MapEntry(key: name, value: photo) in photos.entries) {
      if (!used.contains(name)) continue;
      all.write(
        '$separator\n    ${jsonEncode(name)}: "${base64Encode(photo)}"',
      );
      separator = ',';
    }
    all.write('\n  }\n}');
    return all.toString();
  }

  /// "₱" -> "\u20b1".
  static String _code(String character) =>
      '\\u${character.codeUnitAt(0).toRadixString(16).padLeft(4, '0')}';

  static Backup _read(
    List<dynamic> accounts,
    List<dynamic> bills,
    DateTime savedAt,
    dynamic photos,
  ) {
    final included = {
      for (final MapEntry(key: name, value: photo)
          in (photos as Map<String, dynamic>).entries)
        name: _photo(name, photo),
    };
    final used = <String>{};
    return Backup(
      accounts: [
        for (final a in accounts)
          switch (_account(a)) {
            final account
                when account.photo.isEmpty ||
                    included.containsKey(account.photo) &&
                        used.add(account.photo) =>
              account,
            final account => account.withPhoto(''),
          },
      ],
      bills: [
        for (final b in bills)
          switch (Bill.fromJson(b as Map<String, dynamic>)) {
            final bill when bill.receipt.isEmpty => bill,
            // Its own photo. Two bills with the same one would lose it together.
            final bill
                when included.containsKey(bill.receipt) &&
                    used.add(bill.receipt) =>
              bill,
            // The bill matters more than a photo that is not there.
            final bill => bill.withReceipt(''),
          },
      ],
      savedAt: savedAt,
      photos: included..removeWhere((name, _) => !used.contains(name)),
    );
  }

  /// The name ends up as the name of a file, so it cannot be just anything.
  static Uint8List _photo(String name, dynamic photo) {
    if (!isReceiptName(name)) {
      throw const FormatException('A photo in the backup has a wrong name.');
    }
    return base64Decode(photo as String);
  }

  static SavedAccount _account(dynamic json) {
    final account = SavedAccount.fromJson(json as Map<String, dynamic>);
    // Without the id, its bills cannot be found.
    if (json['id'] == null || account.nickname.trim().isEmpty) {
      throw const FormatException('An account in the backup is damaged.');
    }
    return account;
  }

  /// The same rules as when accounts and bills are typed in.
  void _check() {
    final ids = {for (final account in accounts) account.id};
    final numbers = [
      for (final account in accounts)
        if (account.accountNumber.isNotEmpty) account.accountNumber,
    ];
    final fine =
        ids.length == accounts.length &&
        numbers.toSet().length == numbers.length &&
        {for (final bill in bills) bill.id}.length == bills.length &&
        {for (final bill in bills) (bill.accountId, bill.period)}.length ==
            bills.length &&
        bills.every(
          (bill) =>
              ids.contains(bill.accountId) &&
              bill.amount.isFinite &&
              bill.amount >= 0 &&
              (bill.kwh == null || bill.kwh!.isFinite && bill.kwh! >= 0),
        );
    if (!fine) {
      throw const FormatException(
        'The accounts and bills do not fit together.',
      );
    }
  }
}

/// The file was made by a later version of the app.
class NewerBackupException implements Exception {
  const NewerBackupException();
}
