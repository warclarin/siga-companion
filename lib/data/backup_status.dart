import 'models/bill.dart';
import 'models/saved_account.dart';

/// What this phone knows about the user's backups.
class BackupStatus {
  const BackupStatus({this.lastBackup, this.hiddenOn});

  /// Anything damaged counts as not set.
  BackupStatus.fromJson(Map<String, dynamic> json)
    : this(
        lastBackup: _date(json['lastBackup']),
        hiddenOn: _date(json['hiddenOn']),
      );

  /// Null when no backup was ever saved or restored.
  final DateTime? lastBackup;

  /// The day the user last answered "Not now" on the home screen.
  final DateTime? hiddenOn;

  BackupStatus copyWith({DateTime? lastBackup, DateTime? hiddenOn}) =>
      BackupStatus(
        lastBackup: lastBackup ?? this.lastBackup,
        hiddenOn: hiddenOn ?? this.hiddenOn,
      );

  Map<String, dynamic> toJson() => {
    'lastBackup': lastBackup?.toIso8601String(),
    'hiddenOn': hiddenOn?.toIso8601String(),
  };

  static DateTime? _date(dynamic json) =>
      json is String ? DateTime.tryParse(json) : null;
}

/// With fewer bills, typing them in again is little work.
const _fewestBills = 3;

const _daysUntilOld = 90;
const _daysHidden = 30;

/// Whether the home screen should suggest saving a backup.
bool needsBackup(
  DateTime today, {
  required List<SavedAccount> accounts,
  required List<Bill> bills,
  required BackupStatus status,
}) {
  final ids = {for (final account in accounts) account.id};
  if (bills.where((bill) => ids.contains(bill.accountId)).length <
      _fewestBills) {
    return false;
  }
  bool isPast(DateTime? date, int days) =>
      date == null || _daysBetween(date, today) >= days;
  return isPast(status.lastBackup, _daysUntilOld) &&
      isPast(status.hiddenOn, _daysHidden);
}

/// How old a backup is, in months of 30 days.
int backupMonths(DateTime lastBackup, DateTime today) =>
    _daysBetween(lastBackup, today) ~/ 30;

/// Counted in UTC, where every day has 24 hours.
int _daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;
