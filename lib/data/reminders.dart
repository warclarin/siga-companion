import '../core/language.dart';
import '../core/format.dart';
import 'models/bill.dart';
import 'models/saved_account.dart';

/// What the user wants to be reminded of. Everything is off until they agree.
class ReminderSettings {
  const ReminderSettings({
    this.dueDates = false,
    this.readingDay = false,
    this.missingBill = false,
    this.answered = false,
    this.hiddenMonth,
  });

  /// Anything damaged counts as not set.
  ReminderSettings.fromJson(Map<String, dynamic> json)
    : this(
        dueDates: json['dueDates'] == true,
        readingDay: json['readingDay'] == true,
        missingBill: json['missingBill'] == true,
        answered: json['answered'] == true,
        hiddenMonth: switch (json['hiddenMonth']) {
          final String month => DateTime.tryParse('$month-01'),
          _ => null,
        },
      );

  final bool dueDates;
  final bool readingDay;
  final bool missingBill;

  /// Whether the user has said yes or no to reminders.
  final bool answered;

  /// The month whose missing bills the home screen no longer asks for.
  final DateTime? hiddenMonth;

  ReminderSettings copyWith({
    bool? dueDates,
    bool? readingDay,
    bool? missingBill,
    bool? answered,
    DateTime? hiddenMonth,
  }) => ReminderSettings(
    dueDates: dueDates ?? this.dueDates,
    readingDay: readingDay ?? this.readingDay,
    missingBill: missingBill ?? this.missingBill,
    answered: answered ?? this.answered,
    hiddenMonth: hiddenMonth ?? this.hiddenMonth,
  );

  Map<String, dynamic> toJson() => {
    'dueDates': dueDates,
    'readingDay': readingDay,
    'missingBill': missingBill,
    'answered': answered,
    'hiddenMonth': hiddenMonth?.toIso8601String().substring(0, 7),
  };
}

/// One notification.
typedef Reminder = ({DateTime time, String title, String body});

/// About when notifications come, on the hour.
const _hour = 9;

const _daysBeforeDue = 3;

/// How many months, this one included, get reminders that come every month.
const _monthsAhead = 3;

/// Without a reading day, a missing bill is mentioned from this day on.
const _usualReadingDay = 23;

/// A bill that was read late can still arrive in the first days of the next
/// month.
const _lastDayForLastMonth = 7;

/// The notifications to come after [now], at most one a day, earliest first.
List<Reminder> remindersFor({
  required List<SavedAccount> accounts,
  required List<Bill> bills,
  required ReminderSettings settings,
  required DateTime now,
}) {
  final byDay = <DateTime, List<_Item>>{};
  void add(DateTime day, _Item item) {
    if (DateTime(day.year, day.month, day.day, _hour).isAfter(now)) {
      (byDay[DateTime(day.year, day.month, day.day)] ??= []).add(item);
    }
  }

  if (settings.dueDates) {
    for (final daysLeft in [0, _daysBeforeDue]) {
      for (final account in accounts) {
        for (final bill in bills) {
          final due = bill.dueDate;
          if (bill.accountId != account.id || bill.paid || due == null) {
            continue;
          }
          final when = daysLeft == 0
              ? t('today', 'ngayon')
              : t('in $daysLeft days', 'sa loob ng $daysLeft araw');
          final title = t(
            '${account.nickname} bill due $when',
            'Bill ng ${account.nickname}, due $when',
          );
          final amount = formatPeso(bill.amount);
          add(DateTime(due.year, due.month, due.day - daysLeft), (
            title: title,
            body: t(
              '$amount, due ${monthNames[due.month - 1]} ${due.day}',
              '$amount, due sa ${monthNames[due.month - 1]} ${due.day}',
            ),
            line: '$title: $amount',
          ));
        }
      }
    }
  }

  for (var i = 0; i < _monthsAhead; i++) {
    final month = DateTime(now.year, now.month + i);
    final lastDay = _lastDayOf(month);
    final missing = [
      for (final account in accounts)
        if (!_hasBill(bills, account, month)) account,
    ];

    final readings = <int, List<SavedAccount>>{};
    if (settings.readingDay) {
      for (final account in missing) {
        if (account.readingDay case final day?) {
          (readings[_dayIn(month, day)] ??= []).add(account);
        }
      }
    }
    for (final MapEntry(key: day, value: read) in readings.entries) {
      final title = t(
        'Today is reading day for ${accountNames(read)}',
        'Babasahin ngayon ang metro ng ${accountNames(read)}',
      );
      add(DateTime(month.year, month.month, day), (
        title: title,
        body: t(
          'Add the bill when it arrives.',
          'Idagdag ang bill pagdating nito.',
        ),
        line: title,
      ));
    }

    if (settings.missingBill) {
      final readToday = readings[lastDay] ?? const [];
      final late = [
        for (final account in missing)
          if (!readToday.contains(account)) account,
      ];
      if (late.isNotEmpty) {
        final name = monthNames[month.month - 1];
        add(DateTime(month.year, month.month, lastDay), (
          title: t('Add your $name bill', 'Idagdag ang bill mo ng $name'),
          body: t(
            'No bill yet for ${accountNames(late)}',
            'Wala pang bill ang ${accountNames(late)}',
          ),
          line: t(
            'No $name bill yet for ${accountNames(late)}',
            'Wala pang bill ng $name ang ${accountNames(late)}',
          ),
        ));
      }
    }
  }

  return [
    for (final day in byDay.keys.toList()..sort())
      _reminder(DateTime(day.year, day.month, day.day, _hour), byDay[day]!),
  ];
}

/// The month to ask for on the home screen, and the accounts that have no bill
/// for it. Null when there is nothing to ask for. Months up to [hiddenMonth]
/// are left out.
({DateTime month, List<SavedAccount> accounts})? missingBillsOn(
  DateTime today, {
  required List<SavedAccount> accounts,
  required List<Bill> bills,
  required DateTime? hiddenMonth,
}) {
  final thisMonth = DateTime(today.year, today.month);
  final lastMonth = DateTime(today.year, today.month - 1);
  bool hasBills(SavedAccount account) =>
      bills.any((bill) => bill.accountId == account.id);

  for (final (month, isAsked) in [
    // An account without any bills may be new, so last month is not missing.
    if (today.day <= _lastDayForLastMonth) (lastMonth, hasBills),
    (
      thisMonth,
      (SavedAccount account) =>
          (hasBills(account) || account.readingDay != null) &&
          today.day >=
              _dayIn(thisMonth, account.readingDay ?? _usualReadingDay),
    ),
  ]) {
    if (hiddenMonth != null && !month.isAfter(hiddenMonth)) continue;
    final missing = [
      for (final account in accounts)
        if (isAsked(account) && !_hasBill(bills, account, month)) account,
    ];
    if (missing.isNotEmpty) return (month: month, accounts: missing);
  }
  return null;
}

/// [line] is for when the day has other reminders too.
typedef _Item = ({String title, String body, String line});

Reminder _reminder(DateTime time, List<_Item> items) => items.length == 1
    ? (time: time, title: items.single.title, body: items.single.body)
    : (
        time: time,
        title: t(
          '${items.length} bill reminders',
          '${items.length} paalala tungkol sa bill',
        ),
        body: items.map((item) => item.line).join('\n'),
      );

bool _hasBill(List<Bill> bills, SavedAccount account, DateTime month) =>
    bills.any((bill) => bill.accountId == account.id && bill.period == month);

int _lastDayOf(DateTime month) => DateTime(month.year, month.month + 1, 0).day;

/// [day] in [month], or the month's last day if it is shorter.
int _dayIn(DateTime month, int day) {
  final last = _lastDayOf(month);
  return day < last ? day : last;
}

/// "Home, Rental and Store".
String accountNames(List<SavedAccount> accounts) {
  final names = [for (final account in accounts) account.nickname];
  final last = names.removeLast();
  return names.isEmpty ? last : '${names.join(', ')} ${t('and', 'at')} $last';
}
