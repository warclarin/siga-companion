import 'account_number.dart';
import 'new_id.dart';

/// One of the user's electricity accounts. Bills refer to it by [id], as the
/// account number can be blank or change.
class SavedAccount {
  const SavedAccount({
    required this.id,
    required this.nickname,
    this.accountNumber = '',
  });

  SavedAccount.create({required String nickname, String accountNumber = ''})
    : this(id: newId(), nickname: nickname, accountNumber: accountNumber);

  /// Accounts saved before ids existed get one here. The store writes it back.
  SavedAccount.fromJson(Map<String, dynamic> json)
    : this(
        id: json['id'] as String? ?? newId(),
        nickname: json['nickname'] as String? ?? '',
        accountNumber: plainAccountNumber(
          json['accountNumber'] as String? ?? '',
        ),
      );

  final String id;
  final String nickname;

  /// Without dashes. Empty when the user did not give one.
  final String accountNumber;

  /// The account number for reading, with dashes.
  String get numberLabel => formatAccountNumber(accountNumber);

  Map<String, dynamic> toJson() => {
    'id': id,
    'nickname': nickname,
    'accountNumber': accountNumber,
  };
}
