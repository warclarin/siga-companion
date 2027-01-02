import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/picker_field.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/bill.dart';
import '../../data/models/new_id.dart';
import '../../data/receipt_store.dart';
import '../../providers.dart';
import '../receipts/ask_photo.dart';
import '../receipts/receipt_field.dart';
import '../scan/bill_parser.dart';
import '../scan/scan_section.dart';
import 'month_dialog.dart';
import 'number_input.dart';

final _firstDate = DateTime(2000);
final _lastDate = DateTime(2100, 12, 31);

const referenceMaxLength = 40;

/// Adds a bill to an account, or edits [bill] if one is given. Pops with the
/// billing month once the bill is saved.
class BillForm extends ConsumerStatefulWidget {
  const BillForm({super.key, required this.accountId, this.bill, this.month});

  final String accountId;
  final Bill? bill;

  /// The month to start on. The latest without a bill, unless given.
  final DateTime? month;

  @override
  ConsumerState<BillForm> createState() => _BillFormState();
}

class _BillFormState extends ConsumerState<BillForm> {
  final _formKey = GlobalKey<FormState>();
  final _errorKey = GlobalKey();
  late final _amount = TextEditingController(text: _text(widget.bill?.amount));
  late final _kwh = TextEditingController(text: _text(widget.bill?.kwh));
  late final _note = TextEditingController(text: widget.bill?.note);
  late final _reference = TextEditingController(text: widget.bill?.reference);
  late DateTime _period =
      widget.bill?.period ?? widget.month ?? _latestFreeMonth();
  late DateTime? _dueDate = widget.bill?.dueDate;
  late bool _paid = widget.bill?.paid ?? false;
  late DateTime? _paidDate = widget.bill?.paidDate;
  late String _receipt = widget.bill?.receipt ?? '';

  /// The photo that the saved bill has. Any other is deleted with the form.
  late String _savedReceipt = _receipt;
  late final ReceiptStore _receipts;

  /// What went wrong with the last photo.
  String? _photoError;

  /// A photo is on its way.
  bool _adding = false;

  /// What was filled in from photos of the bill.
  BillScan _scanned = const BillScan();
  bool _reading = false;
  String? _scanNote;
  bool _monthPicked = false;
  bool _saving = false;
  String? _error;

  static String _text(double? number) =>
      number == null ? '' : numberText(number);

  DateTime get _today => DateUtils.dateOnly(ref.read(clockProvider)());

  /// What each kWh comes to so far. A wrong digit shows up here at once.
  String get _costHint {
    final cost = costOfEachKwh(
      parseNumber(_amount.text),
      parseNumber(_kwh.text),
    );
    return cost == null
        ? t(
            'Add it to see your cost per kWh.',
            'Ilagay ito para makita ang presyo kada kWh.',
          )
        : t(
            'About ${formatPeso(cost)} per kWh',
            'Mga ${formatPeso(cost)} kada kWh',
          );
  }

  /// False as soon as the user goes back, even while the screen animates out.
  bool get _isCurrent => ModalRoute.of(context)?.isCurrent ?? false;

  @override
  void initState() {
    super.initState();
    _receipts = ref.read(receiptStoreProvider);
  }

  @override
  void dispose() {
    // While saving, it is not known yet which photo stays.
    if (!_saving) _dropUnsavedReceipt();
    _amount.dispose();
    _kwh.dispose();
    _note.dispose();
    _reference.dispose();
    super.dispose();
  }

  /// Whether another of the account's bills is for [month].
  bool _isTaken(DateTime month) =>
      (ref.read(billsForAccountProvider(widget.accountId)).value ?? []).any(
        (b) => b.id != widget.bill?.id && b.period == month,
      );

  DateTime _latestFreeMonth() {
    var month = DateTime(_today.year, _today.month);
    while (_isTaken(month)) {
      month = DateTime(month.year, month.month - 1);
    }
    return month;
  }

  /// Applies a change made outside the text fields.
  void _change(VoidCallback change) => setState(() {
    change();
    _error = null;
  });

  Future<void> _pickMonth() async {
    final month = await showMonthDialog(
      context,
      initial: _period,
      first: _firstDate,
      last: _lastDate,
    );
    if (month == null || !mounted) return;
    _change(() {
      _period = month;
      _monthPicked = true;
    });
  }

  Future<void> _pickDueDate() async {
    final date = await showDatePicker(
      context: context,
      // An older bill was due around its own month, not around today.
      initialDate:
          _dueDate ??
          (DateUtils.isSameMonth(_period, _today) ? _today : _period),
      currentDate: _today,
      firstDate: _firstDate,
      lastDate: _lastDate,
      helpText: t('Due date', 'Due date'),
    );
    if (date != null && mounted) _change(() => _dueDate = date);
  }

  Future<void> _pickPaidDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _paidDate ?? _today,
      currentDate: _today,
      firstDate: _firstDate,
      lastDate: _lastDate,
      helpText: t('Paid on', 'Petsa ng bayad'),
    );
    if (date != null && mounted) _change(() => _paidDate = date);
  }

  void _dropUnsavedReceipt() {
    if (_receipt != _savedReceipt) unawaited(_receipts.delete(_receipt));
  }

  /// Shows [name] as the receipt. The saved one stays until the bill is saved.
  void _setReceipt(String name) {
    _dropUnsavedReceipt();
    _change(() {
      _receipt = name;
      _photoError = null;
    });
  }

  Future<void> _addReceipt() async {
    setState(() => _adding = true);
    String? error;
    try {
      await withPhoto(
        context,
        ref,
        title: _receipt.isEmpty
            ? t('Add receipt photo', 'Magdagdag ng litrato ng resibo')
            : t('Replace photo', 'Palitan ang litrato'),
        use: (path) async {
          final name = await _receipts.add(path);
          // The user left the form in the meantime.
          mounted ? _setReceipt(name) : await _receipts.delete(name);
        },
      );
    } catch (e) {
      debugPrint('Could not add the receipt: $e');
      error = t(
        'The photo could not be added. Please try again.',
        'Hindi naidagdag ang litrato. Pakisubukan ulit.',
      );
    }
    if (!mounted) return;
    setState(() {
      _adding = false;
      if (error != null) _photoError = error;
    });
  }

  Future<void> _scan() async {
    setState(() {
      _reading = true;
      _scanNote = null;
    });
    String? note;
    try {
      await withPhoto(
        context,
        ref,
        title: t('Scan bill', 'I-scan ang bill'),
        forScan: true,
        use: (path) async {
          final lines = await ref.read(billReaderProvider).read(path);
          if (!mounted) return;
          final scan = parseBill(lines, today: _today);
          note = scan.isEmpty
              ? t(
                  'Nothing could be read from this photo. Try a clearer one, or '
                      'type in the details.',
                  'Walang nabasa sa litratong ito. Sumubok ng mas malinaw, o i-type ang mga detalye.',
                )
              : _fill(scan)
              ? t(
                  'Check these against your bill: ${_scannedNames.join(', ')}.',
                  'Ihambing ang mga ito sa bill mo: ${_scannedNames.join(', ')}.',
                )
              : t(
                  'You already filled in what was read, so nothing was changed.',
                  'Nailagay mo na ang mga nabasa, kaya walang binago.',
                );
        },
      );
    } catch (error) {
      debugPrint('Could not scan the bill: $error');
      note = t(
        'The photo could not be read. Try again, or type in the details.',
        'Hindi mabasa ang litrato. Subukan ulit, o i-type ang mga detalye.',
      );
    }
    if (!mounted) return;
    setState(() {
      _reading = false;
      _scanNote = note;
    });
  }

  String? get _scannedAmount => _scanned.amount?.toStringAsFixed(2);
  String? get _scannedKwh =>
      _scanned.kwh == null ? null : numberText(_scanned.kwh!);

  /// Puts what was read in the fields that are empty or still have what an
  /// earlier photo put there. Anything else is the user's own, and stays. False
  /// if nothing was put anywhere.
  bool _fill(BillScan scan) {
    bool isFree(TextEditingController field, String? scanned) =>
        field.text.trim().isEmpty || field.text == scanned;
    final month = _monthPicked ? null : scan.month;
    final amount = isFree(_amount, _scannedAmount) ? scan.amount : null;
    final dueDate = _dueDate == null || _dueDate == _scanned.dueDate
        ? scan.dueDate
        : null;
    final kwh = isFree(_kwh, _scannedKwh) ? scan.kwh : null;
    if (month == null && amount == null && dueDate == null && kwh == null) {
      return false;
    }
    _scanned = BillScan(
      month: month ?? _scanned.month,
      amount: amount ?? _scanned.amount,
      dueDate: dueDate ?? _scanned.dueDate,
      kwh: kwh ?? _scanned.kwh,
    );
    if (amount != null) _amount.text = _scannedAmount!;
    if (kwh != null) _kwh.text = _scannedKwh!;
    _change(() {
      _period = month ?? _period;
      _dueDate = dueDate ?? _dueDate;
    });
    return true;
  }

  /// The fields that still have what was read.
  List<String> get _scannedNames => [
    if (_scanned.month != null && !_monthPicked) t('month', 'buwan'),
    if (_scanned.amount != null && _amount.text == _scannedAmount)
      t('amount', 'halaga'),
    if (_scanned.dueDate != null && _dueDate == _scanned.dueDate)
      t('due date', 'due date'),
    if (_scanned.kwh != null && _kwh.text == _scannedKwh)
      t('kWh used', 'nagamit na kWh'),
  ];

  Future<void> _submit() async {
    if (_saving || _adding || _reading) return;
    final invalid = _formKey.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      // It can be out of view on a small screen.
      await Scrollable.ensureVisible(invalid.first.context);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final error = await _saveBill();
    if (error == null) _savedReceipt = _receipt;
    if (!mounted) _dropUnsavedReceipt();
    if (!mounted || !_isCurrent) {
      // From here on, closing the form takes care of the photo.
      _saving = false;
      if (error != null) {
        messenger.showSnackBar(SnackBar(content: Text(error)));
      }
      return;
    }
    if (error == null) {
      Navigator.pop(context, _period);
      return;
    }
    setState(() {
      _saving = false;
      _error = error;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_errorKey.currentContext case final context?) {
        Scrollable.ensureVisible(context);
      }
    });
  }

  /// Returns a message to show, or null once the bill is saved.
  Future<String?> _saveBill() async {
    final bill = Bill(
      id: widget.bill?.id ?? newId(),
      accountId: widget.accountId,
      period: _period,
      amount: parseNumber(_amount.text)!,
      dueDate: _dueDate,
      kwh: parseNumber(_kwh.text),
      paid: _paid,
      paidDate: _paidDate,
      reference: _reference.text.trim(),
      receipt: _receipt,
      note: _note.text.trim(),
    );
    try {
      await ref.read(billsProvider.notifier).upsert(bill);
      return null;
    } catch (error) {
      // The store also throws a StateError when it cannot write.
      return error is StateError && mounted && _isTaken(bill.period)
          ? t(
              'You already have a bill for ${bill.periodLabel}. Choose another '
                  'month.',
              'May bill ka na para sa ${bill.periodLabel}. Pumili ng ibang buwan.',
            )
          : t(
              'The bill could not be saved. Please try again.',
              'Hindi na-save ang bill. Pakisubukan ulit.',
            );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.bill == null
            ? t('Add bill', 'Magdagdag ng bill')
            : t('Edit bill', 'I-edit ang bill'),
      ),
    ),
    body: Column(
      children: [
        Expanded(
          child: IgnorePointer(
            ignoring: _saving,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                Gap.md,
                Gap.sm,
                Gap.md,
                Gap.lg,
              ),
              child: Form(
                key: _formKey,
                autovalidateMode: AutovalidateMode.onUserInteractionIfError,
                onChanged: () {
                  if (_error != null) setState(() => _error = null);
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Gap.md,
                  children: [
                    if (_error case final error?)
                      ErrorMessage(error, key: _errorKey),
                    Text(
                      t(
                        'Only the month and the amount are needed.',
                        'Buwan at halaga lang ang kailangan.',
                      ),
                    ),
                    if (widget.bill == null)
                      ScanSection(
                        reading: _reading,
                        onScan: _reading || _adding ? null : _scan,
                        note: _scanNote,
                      ),
                    PickerField(
                      label: t('Month', 'Buwan'),
                      value: formatMonth(_period),
                      onTap: _pickMonth,
                    ),
                    TextFormField(
                      controller: _amount,
                      autofocus: widget.bill == null,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: t('Amount', 'Halaga'),
                        prefixText: '₱ ',
                        errorMaxLines: 3,
                      ),
                      validator: (value) => value!.trim().isEmpty
                          ? t('Enter the amount.', 'Ilagay ang halaga.')
                          : parseNumber(value) == null
                          ? t(
                              'Enter an amount like 2,310.80.',
                              'Maglagay ng halaga gaya ng 2,310.80.',
                            )
                          : null,
                    ),
                    PickerField(
                      label: t('Due date', 'Due date'),
                      value: _dueDate == null ? null : formatDate(_dueDate!),
                      onTap: _pickDueDate,
                      onClear: () => _change(() => _dueDate = null),
                    ),
                    ListenableBuilder(
                      listenable: Listenable.merge([_amount, _kwh]),
                      builder: (_, _) => TextFormField(
                        controller: _kwh,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: t('kWh used', 'nagamit na kWh'),
                          helperText: _costHint,
                          helperMaxLines: 3,
                          errorMaxLines: 3,
                        ),
                        validator: (value) =>
                            value!.trim().isEmpty || parseNumber(value) != null
                            ? null
                            : t(
                                'Enter a number like 245.',
                                'Maglagay ng numero gaya ng 245.',
                              ),
                      ),
                    ),
                    TextFormField(
                      controller: _note,
                      textCapitalization: TextCapitalization.sentences,
                      minLines: 1,
                      maxLines: 3,
                      decoration: InputDecoration(labelText: t('Note', 'Tala')),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(t('Paid', 'Bayad na')),
                      value: _paid,
                      onChanged: (paid) => _change(() {
                        _paid = paid;
                        _paidDate = paid
                            ? widget.bill?.paidDate ?? _today
                            : null;
                      }),
                    ),
                    if (_paid) ...[
                      PickerField(
                        label: t('Paid on', 'Petsa ng bayad'),
                        value: _paidDate == null
                            ? null
                            : formatDate(_paidDate!),
                        onTap: _pickPaidDate,
                        onClear: () => _change(() => _paidDate = null),
                      ),
                      TextFormField(
                        controller: _reference,
                        maxLength: referenceMaxLength,
                        // The limit only matters to someone close to it.
                        buildCounter:
                            (
                              _, {
                              required currentLength,
                              required isFocused,
                              required maxLength,
                            }) => currentLength < 30
                            ? null
                            : Text('$currentLength/$maxLength'),
                        autocorrect: false,
                        enableSuggestions: false,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          labelText: t('Reference number', 'Reference number'),
                          helperText: t(
                            'From your GCash or Maya receipt, if any.',
                            'Mula sa resibo mo sa GCash o Maya, kung mayroon.',
                          ),
                          helperMaxLines: 3,
                        ),
                      ),
                      if (_photoError case final error?) ErrorMessage(error),
                      ReceiptField(
                        name: _receipt,
                        onAdd: _adding || _reading ? null : _addReceipt,
                        onRemove: () => _setReceipt(''),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        // In the body, not bottomNavigationBar, so the keyboard pushes it up.
        BottomActionBar(
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _saving || _adding || _reading ? null : _submit,
              child: Text(
                _saving
                    ? t('Saving…', 'Sine-save…')
                    : t('Save bill', 'I-save ang bill'),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
