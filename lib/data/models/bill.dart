import '../../core/format.dart';

/// One month's electric bill, typed in by the user.
class Bill {
  Bill({
    required this.id,
    required this.accountId,
    required DateTime period,
    required this.amount,
    this.dueDate,
    this.kwh,
    this.paid = false,
    this.paidDate,
    this.reference = '',
    this.receipt = '',
    this.note = '',
  }) : period = DateTime(period.year, period.month);

  /// Throws [FormatException] when something a bill cannot do without is
  /// missing, so damaged data is reported instead of quietly changed.
  factory Bill.fromJson(Map<String, dynamic> json) => switch (json) {
    {
      'id': final String id,
      'accountId': final String accountId,
      'period': final String period,
      'amount': final num amount,
    } =>
      Bill(
        id: id,
        accountId: accountId,
        period: DateTime.parse('$period-01'),
        amount: amount.toDouble(),
        dueDate: _readDay(json['dueDate']),
        kwh: (json['kwh'] as num?)?.toDouble(),
        paid: json['paid'] == true,
        paidDate: _readDay(json['paidDate']),
        reference: json['reference'] as String? ?? '',
        receipt: json['receipt'] as String? ?? '',
        note: json['note'] as String? ?? '',
      ),
    _ => throw const FormatException('A saved bill is damaged.'),
  };

  final String id;
  final String accountId;

  /// The first day of the billing month.
  final DateTime period;
  final double amount;
  final DateTime? dueDate;
  final double? kwh;
  final bool paid;
  final DateTime? paidDate;

  /// The payment's reference number, such as the one from GCash or Maya.
  /// Empty without one.
  final String reference;

  /// The file name of a photo of the receipt, kept by receipt_store.dart. Empty
  /// without one.
  final String receipt;
  final String note;

  String get periodLabel => formatMonth(period);

  /// What each kWh came to, with every charge on the bill included. Null
  /// without usage to divide by.
  double? get costPerKwh => costOfEachKwh(amount, kwh);

  Bill markPaid(DateTime date) =>
      _withPayment(true, DateTime(date.year, date.month, date.day), reference);

  /// Keeps the reference number and the receipt, in case this was a mistake.
  /// They are only shown while the bill is paid.
  Bill markUnpaid() => _withPayment(false, null, reference);

  Bill withReference(String reference) =>
      _withPayment(paid, paidDate, reference);

  Bill withReceipt(String receipt) =>
      _withPayment(paid, paidDate, reference, receipt: receipt);

  Bill _withPayment(
    bool paid,
    DateTime? paidDate,
    String reference, {
    String? receipt,
  }) => Bill(
    id: id,
    accountId: accountId,
    period: period,
    amount: amount,
    dueDate: dueDate,
    kwh: kwh,
    paid: paid,
    paidDate: paidDate,
    reference: reference,
    receipt: receipt ?? this.receipt,
    note: note,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'accountId': accountId,
    'period': _day(period)!.substring(0, 7),
    'amount': amount,
    'dueDate': _day(dueDate),
    'kwh': kwh,
    'paid': paid,
    'paidDate': _day(paidDate),
    'reference': reference,
    'receipt': receipt,
    'note': note,
  };
}

DateTime? _readDay(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;

String? _day(DateTime? date) => date?.toIso8601String().substring(0, 10);

/// Null without an amount, or without usage to divide by.
double? costOfEachKwh(double? amount, double? kwh) =>
    amount != null && kwh != null && kwh > 0 ? amount / kwh : null;

/// True from the day after the due date. A bill without a due date is never
/// overdue.
bool isOverdue(Bill bill, DateTime now) {
  final due = bill.dueDate;
  if (bill.paid || due == null) return false;
  return DateTime(
    now.year,
    now.month,
    now.day,
  ).isAfter(DateTime(due.year, due.month, due.day));
}
