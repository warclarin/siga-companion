import 'account_number.dart';
import 'new_id.dart';

/// One of the user's electricity accounts. Bills refer to it by [id], as the
/// account number can be blank or change.
class SavedAccount {
  const SavedAccount({
    required this.id,
    required this.nickname,
    this.accountNumber = '',
    this.readingDay,
    this.icon = '',
    this.photo = '',
  });

  SavedAccount.create({
    required String nickname,
    String accountNumber = '',
    int? readingDay,
    String icon = '',
    String photo = '',
  }) : this(
         id: newId(),
         nickname: nickname,
         accountNumber: accountNumber,
         readingDay: readingDay,
         icon: icon,
         photo: photo,
       );

  /// Accounts saved before ids existed get one here. The store writes it back.
  SavedAccount.fromJson(Map<String, dynamic> json)
    : this(
        id: json['id'] as String? ?? newId(),
        nickname: json['nickname'] as String? ?? '',
        accountNumber: plainAccountNumber(
          json['accountNumber'] as String? ?? '',
        ),
        readingDay: switch (json['readingDay']) {
          final int day when day >= 1 && day <= 31 => day,
          _ => null,
        },
        icon: json['icon'] as String? ?? '',
        photo: json['photo'] as String? ?? '',
      );

  final String id;
  final String nickname;

  /// Without dashes. Empty when the user did not give one.
  final String accountNumber;

  /// The day of the month the meter is usually read, 1 to 31. In a shorter
  /// month, 29 to 31 mean its last day. Null when the user did not set one.
  final int? readingDay;

  /// The icon the user picked, by its name in AccountKind. Empty for the one
  /// that fits the nickname.
  final String icon;

  /// The file name of a photo to show instead of the icon, kept by
  /// receipt_store.dart. Empty without one.
  final String photo;

  /// The account number for reading, with dashes.
  String get numberLabel => formatAccountNumber(accountNumber);

  SavedAccount withPhoto(String photo) => SavedAccount(
    id: id,
    nickname: nickname,
    accountNumber: accountNumber,
    readingDay: readingDay,
    icon: icon,
    photo: photo,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'nickname': nickname,
    'accountNumber': accountNumber,
    'readingDay': readingDay,
    'icon': icon,
    'photo': photo,
  };
}
