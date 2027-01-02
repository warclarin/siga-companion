import 'models/bill.dart';
import 'models/saved_account.dart';

/// The next date something is due, and the nicknames of the accounts to pay by
/// then. Null when no unpaid bill has a due date still to come.
({DateTime date, List<String> names})? nextDueDate(
  List<SavedAccount> accounts,
  List<Bill> bills,
  DateTime today,
) {
  final dates = [
    for (final bill in bills)
      if (!bill.paid && !isOverdue(bill, today)) ?bill.dueDate,
  ]..sort();
  if (dates.isEmpty) return null;
  final date = dates.first;
  return (
    date: date,
    names: [
      for (final account in accounts)
        if (bills.any(
          (bill) =>
              !bill.paid &&
              bill.accountId == account.id &&
              bill.dueDate == date,
        ))
          account.nickname,
    ],
  );
}
