import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/picker_field.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/account_number.dart';
import '../../data/models/saved_account.dart';
import '../../data/receipt_store.dart';
import '../../providers.dart';
import '../receipts/ask_photo.dart';
import '../receipts/photo_picker.dart';
import 'account_picture.dart';
import 'day_dialog.dart';
import 'nickname.dart';

/// Adds an account, or changes [account] if one is given.
class AddAccountScreen extends ConsumerStatefulWidget {
  const AddAccountScreen({super.key, this.account});

  final SavedAccount? account;

  @override
  ConsumerState<AddAccountScreen> createState() => _AddAccountScreenState();
}

class _AddAccountScreenState extends ConsumerState<AddAccountScreen> {
  final _formKey = GlobalKey<FormState>();
  final _errorKey = GlobalKey();
  late final _nickname = TextEditingController(text: widget.account?.nickname);
  late final _number = TextEditingController(text: widget.account?.numberLabel);
  final _numberFocus = FocusNode();
  late int? _readingDay = widget.account?.readingDay;
  late String _icon = widget.account?.icon ?? '';
  late String _photo = widget.account?.photo ?? '';

  /// The photo that the saved account has. Any other is deleted with the form.
  late String _savedPhoto = _photo;
  late final ReceiptStore _photos;

  /// A photo is on its way.
  bool _adding = false;
  String? _photoError;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _photos = ref.read(receiptStoreProvider);
  }

  @override
  void dispose() {
    // While saving, it is not known yet which photo stays.
    if (!_saving) _dropUnsavedPhoto();
    _nickname.dispose();
    _number.dispose();
    _numberFocus.dispose();
    super.dispose();
  }

  /// False as soon as the user goes back, even while the screen animates out.
  bool get _isCurrent => ModalRoute.of(context)?.isCurrent ?? false;

  void _clearError() {
    if (_error != null) setState(() => _error = null);
  }

  /// Scrolls to a message that may be out of sight on a small screen.
  void _reveal(BuildContext? Function() find, {double alignment = 0}) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (find() case final context? when context.mounted) {
          Scrollable.ensureVisible(context, alignment: alignment);
        }
      });

  void _dropUnsavedPhoto() {
    if (_photo != _savedPhoto) unawaited(_photos.delete(_photo));
  }

  /// Shows [name] as the photo. The saved one stays until the account is saved.
  void _setPhoto(String name) {
    _dropUnsavedPhoto();
    setState(() {
      _photo = name;
      _photoError = null;
    });
  }

  Future<void> _addPhoto() async {
    setState(() => _adding = true);
    String? error;
    try {
      await withPhoto(
        context,
        ref,
        title: t('Photo of the account', 'Litrato ng account'),
        purpose: PhotoUse.account,
        use: (path) async {
          final name = await _photos.add(path);
          // The user left the form in the meantime.
          mounted ? _setPhoto(name) : await _photos.delete(name);
        },
      );
    } catch (e) {
      debugPrint('Could not add the photo: $e');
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

  Future<void> _submit() async {
    if (_saving || _adding) return;
    final invalid = _formKey.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      _reveal(() => invalid.first.context);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final nickname = _nickname.text.trim();
    final error = await _save(nickname, plainAccountNumber(_number.text));
    if (error == null) _savedPhoto = _photo;
    if (!mounted) _dropUnsavedPhoto();
    if (error != null && mounted && _isCurrent) {
      setState(() {
        _saving = false;
        _error = error;
      });
      _reveal(() => _errorKey.currentContext, alignment: 1);
      return;
    }
    // From here on, closing the form takes care of the photo.
    _saving = false;
    final done = widget.account == null
        ? t('$nickname added', 'Naidagdag ang $nickname')
        : t('$nickname updated', 'Na-update ang $nickname');
    messenger.showSnackBar(
      SnackBar(
        content: Text(error ?? done),
        duration: const Duration(seconds: 3),
      ),
    );
    if (mounted && _isCurrent) Navigator.pop(context);
  }

  /// Returns a message to show, or null once the account is saved.
  Future<String?> _save(String nickname, String number) async {
    final accounts = ref.read(accountsProvider.notifier);
    try {
      if (widget.account case final account?) {
        await accounts.edit(
          SavedAccount(
            id: account.id,
            nickname: nickname,
            accountNumber: number,
            readingDay: _readingDay,
            icon: _icon,
            photo: _photo,
          ),
        );
      } else {
        await accounts.add(
          SavedAccount.create(
            nickname: nickname,
            accountNumber: number,
            readingDay: _readingDay,
            icon: _icon,
            photo: _photo,
          ),
        );
      }
      return null;
    } catch (_) {
      // A failed write can throw the same type of error as a duplicate number,
      // so look for the number itself.
      return mounted && _isTaken(number)
          ? t(
              'You have already saved account ${formatAccountNumber(number)}.',
              'Naka-save na ang account ${formatAccountNumber(number)}.',
            )
          : t(
              'The account could not be saved. Please try again.',
              'Hindi na-save ang account. Pakisubukan ulit.',
            );
    }
  }

  Future<void> _pickReadingDay() async {
    final day = await showDayDialog(context, initial: _readingDay);
    if (day != null && mounted) setState(() => _readingDay = day);
  }

  bool _isTaken(String number) =>
      number.isNotEmpty &&
      (ref.read(accountsProvider).value ?? []).any(
        (a) => a.id != widget.account?.id && a.accountNumber == number,
      );

  @override
  Widget build(BuildContext context) {
    final adding = widget.account == null;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          adding
              ? t('Add account', 'Magdagdag ng account')
              : t('Edit account', 'I-edit ang account'),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                Gap.md,
                Gap.sm,
                Gap.md,
                Gap.lg,
              ),
              child: Form(
                key: _formKey,
                onChanged: _clearError,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      t(
                        'Give the account a name you will recognize.',
                        'Bigyan ang account ng pangalang madali mong makikilala.',
                      ),
                    ),
                    const SizedBox(height: Gap.lg),
                    NicknameField(
                      controller: _nickname,
                      enabled: !_saving,
                      onSubmitted: _numberFocus.requestFocus,
                    ),
                    _Suggestions(controller: _nickname, enabled: !_saving),
                    const SizedBox(height: Gap.lg),
                    AccountPictureField(
                      nickname: _nickname,
                      icon: _icon,
                      photo: _photo,
                      onIcon: _saving || _adding
                          ? null
                          : (kind) => setState(() => _icon = kind.name),
                      onAddPhoto: _saving || _adding ? null : _addPhoto,
                      onRemovePhoto: _saving || _adding
                          ? null
                          : () => _setPhoto(''),
                    ),
                    if (_photoError case final error?) ErrorMessage(error),
                    const SizedBox(height: Gap.lg),
                    TextFormField(
                      controller: _number,
                      focusNode: _numberFocus,
                      enabled: !_saving,
                      // The same keyboard as for a bill amount.
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [AccountNumberFormatter()],
                      autovalidateMode:
                          AutovalidateMode.onUserInteractionIfError,
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        labelText: t(
                          'Account number (optional)',
                          'Account number (opsyonal)',
                        ),
                        hintText: '00-00000-000',
                        errorMaxLines: 3,
                        helperText: t(
                          'Printed on your bill. Copied when you pay.',
                          'Nakasulat sa bill mo. Kinokopya kapag magbabayad ka.',
                        ),
                        helperMaxLines: 3,
                      ),
                      // A missing digit could send a payment to the wrong
                      // account.
                      validator: (value) {
                        final digits = plainAccountNumber(value!).length;
                        return digits == 0 || digits == accountNumberLength
                            ? null
                            : t(
                                'Enter all $accountNumberLength digits, or leave '
                                    'it blank.',
                                'Ilagay ang lahat ng $accountNumberLength na numero, o iwanang blangko.',
                              );
                      },
                      onFieldSubmitted: (_) => _submit(),
                    ),
                    const SizedBox(height: Gap.lg),
                    PickerField(
                      label: t(
                        'Reading day (optional)',
                        'Araw ng pagbasa ng metro (opsyonal)',
                      ),
                      value: switch (_readingDay) {
                        final day? => t(
                          'Every ${ordinal(day)}',
                          'Tuwing ${ordinal(day)}',
                        ),
                        null => null,
                      },
                      helperText: t(
                        'The day your meter is usually read. Used to remind '
                            'you.',
                        'Ang araw na karaniwang binabasa ang metro mo. Ginagamit sa pagpapaalala.',
                      ),
                      onTap: _saving ? null : _pickReadingDay,
                      clearTooltip: t(
                        'Clear reading day',
                        'Alisin ang araw ng pagbasa',
                      ),
                      onClear: _saving
                          ? null
                          : () => setState(() => _readingDay = null),
                    ),
                    if (_error case final error?)
                      Padding(
                        key: _errorKey,
                        padding: const EdgeInsets.only(top: Gap.md),
                        child: ErrorMessage(error),
                      ),
                  ],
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
                child: Text(
                  _saving
                      ? t('Saving…', 'Sine-save…')
                      : adding
                      ? t('Save account', 'I-save ang account')
                      : t('Save changes', 'I-save ang binago'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Chips that fill in [controller]. The one matching its text is selected.
class _Suggestions extends StatelessWidget {
  const _Suggestions({required this.controller, required this.enabled});

  final TextEditingController controller;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text(
          t('Suggestions', 'Mga mungkahi'),
          style: theme.textTheme.bodySmall,
        ),
        ListenableBuilder(
          listenable: controller,
          builder: (_, _) => Wrap(
            spacing: Gap.sm,
            children: [
              for (final AccountKind(:suggestion, :icon, :color)
                  in AccountKind.values)
                if (suggestion case final option?)
                  ChoiceChip(
                    // The selected chip shows a check mark there instead.
                    avatar: controller.text.trim() == option
                        ? null
                        : Icon(icon, color: color),
                    label: Text(option),
                    selected: controller.text.trim() == option,
                    onSelected: enabled
                        ? (_) => controller.text = option
                        : null,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    labelStyle: theme.textTheme.labelMedium,
                    backgroundColor: scheme.surfaceContainerLowest,
                    selectedColor: scheme.primaryContainer,
                    side: BorderSide(color: scheme.outlineVariant),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(Corner.sm),
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}
