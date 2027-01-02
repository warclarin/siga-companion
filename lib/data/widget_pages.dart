import '../core/language.dart';
import '../core/format.dart';
import 'models/bill.dart';
import 'models/saved_account.dart';
import 'next_due.dart';

/// What the home screen widget says from the start of the day [from], until the
/// next page takes over. Null [from] is for the first page, which has no start.
/// Empty texts are not shown.
typedef WidgetPage = ({
  DateTime? from,
  String label,
  String headline,
  String overdue,
  String detail,
});

WidgetPage _page({
  DateTime? from,
  String label = '',
  required String headline,
  String overdue = '',
  String detail = '',
}) => (
  from: from,
  label: label,
  headline: headline,
  overdue: overdue,
  detail: detail,
);

/// Instead of an amount that may be wrong.
List<WidgetPage> get unreadablePages => [
  _page(
    headline: t('Open the app', 'Buksan ang app'),
    detail: t('Your bills could not be read.', 'Hindi mabasa ang mga bill mo.'),
  ),
];

/// Everything the widget will have to say if no bill changes, earliest first.
/// The phone shows the last page that has started, so the widget stays right
/// while the app is closed. Only the day after a due date changes anything.
///
/// Anyone can see a home screen, so account numbers are left out.
List<WidgetPage> widgetPages(List<SavedAccount> accounts, List<Bill> allBills) {
  // Bills of deleted accounts do not count.
  final bills = [
    for (final bill in allBills)
      if (accounts.any((account) => account.id == bill.accountId)) bill,
  ];
  if (bills.isEmpty) {
    return [
      _page(
        headline: t('No bills yet', 'Wala pang bill'),
        detail: t('Open the app to add one.', 'Buksan ang app para magdagdag.'),
      ),
    ];
  }
  final unpaid = [
    for (final bill in bills)
      if (!bill.paid) bill,
  ];
  if (unpaid.isEmpty) {
    return [
      _page(
        headline: t('All paid up', 'Bayad na lahat'),
        detail: t('Nothing to pay.', 'Wala kang babayaran.'),
      ),
    ];
  }

  final total = formatPeso(unpaid.fold(0, (sum, bill) => sum + bill.amount));
  final daysAfterDue = {
    for (final bill in unpaid)
      if (bill.dueDate case final due?)
        DateTime(due.year, due.month, due.day + 1),
  }.toList()..sort();

  WidgetPage owed(DateTime? from) {
    // Before the first of those days nothing is overdue.
    final overdue = from == null
        ? 0
        : unpaid.where((bill) => isOverdue(bill, from)).length;
    final next = nextDueDate(accounts, unpaid, from ?? DateTime(0));
    return _page(
      from: from,
      label: t('Total unpaid', 'Kabuuang babayaran'),
      headline: total,
      overdue: overdue == 0
          ? ''
          : t('${_bills(overdue)} overdue', '${_bills(overdue)} na overdue'),
      detail: switch (next) {
        // The date comes first, so a long name cannot push it out.
        (:final date, :final names) =>
          '${t('Due', 'Due sa')} ${monthNames[date.month - 1]} ${date.day}: '
              '${names.length > 2 ? t('${names.length} accounts', '${names.length} account') : names.join(t(' and ', ' at '))}',
        null when overdue == 0 => t(
          '${_bills(unpaid.length)}, no due date',
          '${_bills(unpaid.length)}, walang due date',
        ),
        null => '',
      },
    );
  }

  return [owed(null), ...daysAfterDue.map(owed)];
}

String _bills(int count) =>
    t('$count ${count == 1 ? 'bill' : 'bills'}', '$count bill');
