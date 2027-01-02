import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/picker_field.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/bill.dart';
import '../../data/models/new_id.dart';
import '../../data/receipt_store.dart';
import '../../providers.dart';
import '../receipts/ask_photo.dart';
import '../receipts/photo_picker.dart';
import '../receipts/receipt_field.dart';
import 'month_dialog.dart';
import 'number_input.dart';

final _firstDate = DateTime(2000);
final _lastDate = DateTime(2100, 12, 31);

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
  late DateTime _period =
      widget.bill?.period ?? widget.month ?? _latestFreeMonth();
  late DateTime? _dueDate = widget.bill?.dueDate;
  late bool _paid = widget.bill?.paid ?? false;
  late DateTime? _paidDate = widget.bill?.paidDate;
  late final _photo = _FormPhoto(widget.bill?.photo ?? '');
  late final _receipt = _FormPhoto(widget.bill?.receipt ?? '');
  late final ReceiptStore _photos;

  /// A photo is on its way.
  bool _adding = false;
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
        ? 'Add it to see your cost per kWh.'
        : 'About ${formatPeso(cost)} per kWh';
  }

  /// False as soon as the user goes back, even while the screen animates out.
  bool get _isCurrent => ModalRoute.of(context)?.isCurrent ?? false;

  @override
  void initState() {
    super.initState();
    _photos = ref.read(receiptStoreProvider);
  }

  @override
  void dispose() {
    // While saving, it is not known yet which photo stays.
    if (!_saving) _dropUnsavedPhotos();
    _amount.dispose();
    _kwh.dispose();
    _note.dispose();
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
    if (month != null && mounted) _change(() => _period = month);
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
      helpText: 'Due date',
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
      helpText: 'Paid on',
    );
    if (date != null && mounted) _change(() => _paidDate = date);
  }

  void _dropUnsavedPhotos() {
    _dropUnsaved(_photo);
    _dropUnsaved(_receipt);
  }

  void _dropUnsaved(_FormPhoto photo) {
    if (photo.name != photo.saved) unawaited(_photos.delete(photo.name));
  }

  /// Shows [name] in the form. The saved one stays until the bill is saved.
  void _setPhoto(_FormPhoto photo, String name) {
    _dropUnsaved(photo);
    _change(() {
      photo
        ..name = name
        ..error = null;
    });
  }

  Future<void> _addPhoto(_FormPhoto photo, String addLabel) async {
    setState(() => _adding = true);
    String? error;
    try {
      await withPhoto(
        context,
        ref,
        title: photo.name.isEmpty ? addLabel : 'Replace photo',
        purpose: PhotoUse.paper,
        use: (path) async {
          final name = await _photos.add(path);
          // The user left the form in the meantime.
          mounted ? _setPhoto(photo, name) : await _photos.delete(name);
        },
      );
    } catch (e) {
      debugPrint('Could not add the photo: $e');
      error = 'The photo could not be added. Please try again.';
    }
    if (!mounted) return;
    setState(() {
      _adding = false;
      if (error != null) photo.error = error;
    });
  }

  Future<void> _submit() async {
    if (_saving || _adding) return;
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
    if (error == null) {
      _photo.saved = _photo.name;
      _receipt.saved = _receipt.name;
    }
    if (!mounted) _dropUnsavedPhotos();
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
      photo: _photo.name,
      receipt: _receipt.name,
      note: _note.text.trim(),
    );
    try {
      await ref.read(billsProvider.notifier).upsert(bill);
      return null;
    } catch (error) {
      // The store also throws a StateError when it cannot write.
      return error is StateError && mounted && _isTaken(bill.period)
          ? 'You already have a bill for ${bill.periodLabel}. Choose another '
                'month.'
          : 'The bill could not be saved. Please try again.';
    }
  }

  List<Widget> _photoField(_FormPhoto photo, String title, String addLabel) => [
    if (photo.error case final error?) ErrorMessage(error),
    ReceiptField(
      title: title,
      addLabel: addLabel,
      name: photo.name,
      onAdd: _adding ? null : () => _addPhoto(photo, addLabel),
      onRemove: () => _setPhoto(photo, ''),
    ),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.bill == null ? 'Add bill' : 'Edit bill')),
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
                    const Text('Only the month and the amount are needed.'),
                    ..._photoField(_photo, 'Bill photo', 'Add bill photo'),
                    PickerField(
                      label: 'Month',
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
                      decoration: const InputDecoration(
                        labelText: 'Amount',
                        prefixText: '₱ ',
                        errorMaxLines: 3,
                      ),
                      validator: (value) => value!.trim().isEmpty
                          ? 'Enter the amount.'
                          : parseNumber(value) == null
                          ? 'Enter an amount like 2,310.80.'
                          : null,
                    ),
                    PickerField(
                      label: 'Due date',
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
                          labelText: 'kWh used',
                          helperText: _costHint,
                          helperMaxLines: 3,
                          errorMaxLines: 3,
                        ),
                        validator: (value) =>
                            value!.trim().isEmpty || parseNumber(value) != null
                            ? null
                            : 'Enter a number like 245.',
                      ),
                    ),
                    TextFormField(
                      controller: _note,
                      textCapitalization: TextCapitalization.sentences,
                      minLines: 1,
                      maxLines: 3,
                      decoration: const InputDecoration(labelText: 'Note'),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Paid'),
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
                        label: 'Paid on',
                        value: _paidDate == null
                            ? null
                            : formatDate(_paidDate!),
                        onTap: _pickPaidDate,
                        onClear: () => _change(() => _paidDate = null),
                      ),
                      ..._photoField(_receipt, 'Receipt', 'Add receipt photo'),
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
              onPressed: _saving || _adding ? null : _submit,
              child: Text(_saving ? 'Saving…' : 'Save bill'),
            ),
          ),
        ),
      ],
    ),
  );
}

/// A photo while its bill is being edited.
class _FormPhoto {
  _FormPhoto(this.name) : saved = name;

  /// Empty without a photo.
  String name;

  /// The photo that the saved bill has. Any other is deleted with the form.
  String saved;

  /// What went wrong with the last one.
  String? error;
}
