import 'dart:convert';

import 'models/bill.dart';
import 'models/saved_account.dart';

/// Every account and bill, as kept in a file the user saves.
class Backup {
  const Backup({
    required this.accounts,
    required this.bills,
    required this.savedAt,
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
                : Backup(
                    accounts: [for (final a in accounts) _account(a)],
                    bills: [
                      for (final b in bills)
                        Bill.fromJson(b as Map<String, dynamic>),
                    ],
                    savedAt: DateTime.parse(savedAt),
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
  static const _version = 1;

  final List<SavedAccount> accounts;
  final List<Bill> bills;
  final DateTime savedAt;

  String encode() {
    final ids = {for (final account in accounts) account.id};
    return const JsonEncoder.withIndent('  ').convert({
      'app': _app,
      'version': _version,
      'savedAt': savedAt.toIso8601String(),
      'accounts': [for (final account in accounts) account.toJson()],
      'bills': [
        for (final bill in bills)
          // One without an account is never shown.
          if (ids.contains(bill.accountId)) bill.toJson(),
      ],
    });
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
