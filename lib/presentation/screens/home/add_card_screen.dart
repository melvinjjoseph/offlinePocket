import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../core/banks/bank_registry.dart';
import '../../../core/config/app_config.dart';
import '../../../domain/card_fields.dart';
import '../../../domain/entities/card_entry.dart';
import '../../../domain/entities/document_field.dart';
import '../../providers/app_providers.dart';
import '../../providers/card_providers.dart';
import '../../providers/settings_provider.dart';
import '../scanner/card_scanner_screen.dart';
import '../../widgets/bank_logo.dart';
import '../../widgets/bank_picker.dart';
import '../../widgets/encrypted_image.dart';
import '../../widgets/fullscreen_gallery.dart';

const _uuid = Uuid();

typedef _Field = ({
  TextEditingController key,
  TextEditingController value,
  bool sensitive,
  bool readOnlyKey,
  FieldType type,
  String? regex,
});

class AddCardScreen extends ConsumerStatefulWidget {
  const AddCardScreen({super.key, this.initialCard});

  /// When set, the screen operates in edit mode pre-populated from this card.
  final CardEntry? initialCard;

  @override
  ConsumerState<AddCardScreen> createState() => _AddCardScreenState();
}

class _AddCardScreenState extends ConsumerState<AddCardScreen> {
  final _formKey = GlobalKey<FormState>();
  final _labelController = TextEditingController();
  String _category = 'creditCard';
  final List<_Field> _fields = [];
  String? _frontPath;
  String? _backPath;
  List<String> _rawOcrLines = [];

  bool _isEditing = false;
  String? _cardId;
  // PIN fields kept out of the form while "Store card PINs" is off; written
  // back unchanged on save so hiding never deletes a stored PIN.
  final List<DocumentField> _hiddenPinFields = [];
  // Issuing bank (payment cards only). Null = not chosen yet.
  String? _bankCode;
  // The user said "Change" on a suggestion — stop suggesting.
  bool _suggestionDismissed = false;
  // Paths to delete from disk after a successful save (replaced / removed images).
  final List<String> _pathsToDelete = [];

  @override
  void initState() {
    super.initState();
    final initial = widget.initialCard;
    if (initial != null) {
      _isEditing = true;
      _cardId = initial.id;
      _category = initial.category;
      _bankCode = initial.bankCode;
      _labelController.text = initial.label;
      _frontPath = initial.frontImagePath;
      _backPath = initial.backImagePath;
      final config = ref.read(appConfigProvider).valueOrNull ?? AppConfig.fallback;
      final catFields = config.categoryById(initial.category)?.fields ?? [];
      final storePins = ref.read(settingsProvider).storePins;
      for (final f in initial.fields) {
        if (isPinField(f) && !storePins) {
          _hiddenPinFields.add(f);
          continue;
        }
        final configField = catFields.where(
          (fc) => fc.name.toLowerCase() == f.key.toLowerCase(),
        ).firstOrNull;
        final pin = isPinField(f);
        _fields.add((
          // A PIN row keeps its managed shape: fixed key (renaming it would
          // turn it into an ordinary, shareable field), 4–6 digit rule.
          key: TextEditingController(text: pin ? kPinFieldKey : f.key),
          value: TextEditingController(text: f.value),
          sensitive: pin || f.isSensitive,
          readOnlyKey: pin,
          type: pin ? FieldType.masked : f.type,
          regex: pin ? kPinRegex : configField?.regex,
        ));
      }
      _ensurePinRow();
    } else {
      _populateDefaultFields(AppConfig.fallback);
    }
  }

  /// Adds an empty PIN row for payment cards while "Store card PINs" is on.
  void _ensurePinRow() {
    if (!ref.read(settingsProvider).storePins) return;
    if (!kPinCategories.contains(_category)) return;
    if (_fields.any((f) => f.key.text.trim().toUpperCase() == kPinFieldKey)) {
      return;
    }
    _fields.add((
      key: TextEditingController(text: kPinFieldKey),
      value: TextEditingController(),
      sensitive: true,
      readOnlyKey: true,
      type: FieldType.masked,
      regex: kPinRegex,
    ));
  }

  void _populateDefaultFields(AppConfig config) {
    for (final f in _fields) {
      f.key.dispose();
      f.value.dispose();
    }
    _fields.clear();
    final catConfig = config.categoryById(_category);
    for (final fc in catConfig?.fields ?? <FieldConfig>[]) {
      _fields.add((
        key: TextEditingController(text: fc.name),
        value: TextEditingController(),
        sensitive: fc.sensitive,
        readOnlyKey: true,
        type: fc.type,
        regex: fc.regex,
      ));
    }
    _ensurePinRow();
    setState(() {});
  }

  void _addField() {
    setState(() {
      _fields.add((
        key: TextEditingController(),
        value: TextEditingController(),
        sensitive: false,
        readOnlyKey: false,
        type: FieldType.text,
        regex: null,
      ));
    });
  }

  Future<void> _scan() async {
    final result = await Navigator.of(context).push<ScanResult>(
      MaterialPageRoute(builder: (_) => const CardScannerScreen()),
    );
    if (result == null) return;

    setState(() {
      // Schedule any paths being replaced for cleanup after save.
      if (_frontPath != null && _frontPath != result.frontImagePath) {
        _pathsToDelete.add(_frontPath!);
      }
      if (result.backImagePath != null &&
          _backPath != null &&
          _backPath != result.backImagePath) {
        _pathsToDelete.add(_backPath!);
      }

      _frontPath = result.frontImagePath;
      // In edit mode keep the existing back image if the user skipped re-scanning it.
      _backPath = result.backImagePath ?? (_isEditing ? _backPath : null);
      _rawOcrLines = result.extraction.rawLines;

      for (final extracted in result.extraction.fields) {
        final keyLower = extracted.key.toLowerCase();
        final existing =
            _fields.where((f) => f.key.text.toLowerCase() == keyLower);
        if (existing.isNotEmpty) {
          existing.first.value.text = extracted.value;
        } else {
          _fields.add((
            key: TextEditingController(text: extracted.key),
            value: TextEditingController(text: extracted.value),
            sensitive: extracted.isSensitive,
            readOnlyKey: false,
            type: extracted.type,
            regex: null,
          ));
        }
      }
    });
  }

  void _removeImage(String path) {
    setState(() {
      _pathsToDelete.add(path);
      if (_frontPath == path) _frontPath = null;
      if (_backPath == path) _backPath = null;
    });
  }

  void _addRawLine(String text) {
    setState(() {
      _fields.add((
        key: TextEditingController(),
        value: TextEditingController(text: text),
        sensitive: false,
        readOnlyKey: false,
        type: FieldType.text,
        regex: null,
      ));
      _rawOcrLines.remove(text);
    });
  }

  void _showRawLineOptions(String text) {
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text('"$text"',
                  style: Theme.of(context).textTheme.bodyMedium,
                  textAlign: TextAlign.center),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.label_outline),
              title: const Text('Use as card label'),
              onTap: () {
                _labelController.text = text;
                setState(() => _rawOcrLines.remove(text));
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.add_box_outlined),
              title: const Text('Add as field value'),
              onTap: () {
                Navigator.pop(context);
                _addRawLine(text);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate(_Field f) async {
    // MM/YY format (card expiry) has a 2-digit year in its regex; full dates have 4-digit.
    final isMonthYear = f.regex != null
        ? !f.regex!.contains('{4}')
        : f.key.text.toLowerCase().contains('expiry');

    if (isMonthYear) {
      final now = DateTime.now();
      int month = now.month;
      int year = now.year;
      final existing = f.value.text;
      if (existing.length >= 5 && existing[2] == '/') {
        month = int.tryParse(existing.substring(0, 2)) ?? month;
        final yy = int.tryParse(existing.substring(3));
        if (yy != null) year = 2000 + yy;
      }
      final result = await showDialog<(int, int)>(
        context: context,
        builder: (_) => _MonthYearPickerDialog(initialMonth: month, initialYear: year),
      );
      if (result != null && mounted) {
        f.value.text =
            '${result.$1.toString().padLeft(2, '0')}/${(result.$2 % 100).toString().padLeft(2, '0')}';
        setState(() {});
      }
    } else {
      final picked = await showDatePicker(
        context: context,
        initialDate: DateTime(2000),
        firstDate: DateTime(1900),
        lastDate: DateTime.now().add(const Duration(days: 365 * 30)),
      );
      if (picked != null && mounted) {
        f.value.text =
            '${picked.day.toString().padLeft(2, '0')}/${picked.month.toString().padLeft(2, '0')}/${picked.year}';
        setState(() {});
      }
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final fields = _fields
        .where((f) => f.key.text.isNotEmpty && f.value.text.isNotEmpty)
        .mapIndexed(
          (i, f) => DocumentField(
            key: f.key.text.trim(),
            value: f.value.text.trim(),
            type: f.type,
            isSensitive: f.sensitive,
          ),
        )
        .toList()
      ..addAll(_hiddenPinFields);

    final card = CardEntry(
      id: _isEditing ? _cardId! : _uuid.v4(),
      category: _category,
      label: _labelController.text.trim(),
      fields: fields,
      createdAt: _isEditing ? widget.initialCard!.createdAt : DateTime.now(),
      // Editing must not unpin a favourite.
      isFavorite: widget.initialCard?.isFavorite ?? false,
      bankCode: kPinCategories.contains(_category) ? _bankCode : null,
      frontImagePath: _frontPath,
      backImagePath: _backPath,
    );

    if (_isEditing) {
      await ref.read(cardsNotifierProvider.notifier).updateCard(card);
    } else {
      await ref.read(cardsNotifierProvider.notifier).save(card);
    }

    // Clean up replaced / removed image files after successful DB write.
    for (final path in _pathsToDelete) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }

    if (mounted) Navigator.of(context).pop();
  }

  /// Detection runs on the first sensitive field with ≥6 digits (the card
  /// number), live as the user types or after a scan fills it.
  Bank? _suggestedBank(BankRegistry registry) {
    if (_bankCode != null || _suggestionDismissed) return null;
    for (final f in _fields) {
      if (!f.sensitive) continue;
      if (f.key.text.trim().toUpperCase() == kPinFieldKey) continue;
      final hit = registry.detect(f.value.text);
      if (hit != null) return hit;
    }
    return null;
  }

  Future<void> _pickBank(BankRegistry registry) async {
    final code = await showBankPicker(context, registry, current: _bankCode);
    if (code == null || !mounted) return;
    setState(() {
      _bankCode = code.isEmpty ? null : code;
      _suggestionDismissed = true;
    });
  }

  Widget _buildBankSection(BuildContext context) {
    final registry = ref.watch(bankRegistryProvider).valueOrNull;
    if (registry == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final chosen = registry.byCode(_bankCode);
    final suggested = _suggestedBank(registry);

    if (suggested != null) {
      return Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            BankLogo(bankCode: suggested.code, size: 28),
            const SizedBox(width: 12),
            Expanded(child: Text('Looks like ${suggested.name}')),
            TextButton(
              onPressed: () => _pickBank(registry),
              child: const Text('Change'),
            ),
            FilledButton(
              onPressed: () => setState(() => _bankCode = suggested.code),
              child: const Text('Correct'),
            ),
          ],
        ),
      );
    }

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: chosen == null
          ? const Icon(Icons.account_balance_outlined)
          : SizedBox(
              width: 40,
              child: Center(child: BankLogo(bankCode: chosen.code, size: 32))),
      title: Text(chosen?.name ?? 'Choose bank'),
      subtitle: chosen == null ? const Text('Shows the bank logo on this card') : null,
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _pickBank(registry),
    );
  }

  @override
  void dispose() {
    _labelController.dispose();
    for (final f in _fields) {
      f.key.dispose();
      f.value.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config =
        ref.watch(appConfigProvider).valueOrNull ?? AppConfig.fallback;
    final categories = config.categories;

    if (!categories.any((c) => c.id == _category)) {
      _category = categories.isNotEmpty ? categories.first.id : 'creditCard';
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Card' : 'Add Card'),
        actions: [TextButton(onPressed: _save, child: const Text('Save'))],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // ── Scan button ───────────────────────────────────────────────
            OutlinedButton.icon(
              onPressed: _scan,
              icon: const Icon(Icons.document_scanner_outlined),
              label: Text(_isEditing ? 'Re-scan Card' : 'Scan Card'),
            ),
            // ── Scanned images ───────────────────────────────────────────
            if (_frontPath != null || _backPath != null) ...[
              const SizedBox(height: 12),
              Builder(builder: (context) {
                final pages = <(String, String)>[
                  if (_frontPath != null) ('Front', _frontPath!),
                  if (_backPath != null) ('Back', _backPath!),
                ];
                return Row(
                  children: [
                    for (var i = 0; i < pages.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      _SideThumb(
                        label: pages[i].$1,
                        path: pages[i].$2,
                        onTap: () => openFullscreenGallery(context, pages, i),
                        onRemove: () => _removeImage(pages[i].$2),
                      ),
                    ],
                  ],
                );
              }),
            ],
            const SizedBox(height: 16),
            // ── Category & label ─────────────────────────────────────────
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Category'),
              items: categories
                  .map((c) => DropdownMenuItem(
                        value: c.id,
                        child: Row(
                          children: [
                            Icon(c.iconData, size: 18),
                            const SizedBox(width: 8),
                            Text(c.label),
                          ],
                        ),
                      ))
                  .toList(),
              onChanged: (v) {
                if (v == null) return;
                setState(() => _category = v);
                // Only reset to defaults if the form is still pristine — no scan
                // data and no manually entered values.
                final hasData = _frontPath != null ||
                    _backPath != null ||
                    _fields.any((f) => f.value.text.isNotEmpty);
                if (!_isEditing && !hasData) _populateDefaultFields(config);
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _labelController,
              decoration:
                  const InputDecoration(labelText: 'Label (e.g. My Visa Card)'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            if (kPinCategories.contains(_category)) ...[
              const SizedBox(height: 12),
              ListenableBuilder(
                listenable: Listenable.merge([for (final f in _fields) f.value]),
                builder: (context, _) => _buildBankSection(context),
              ),
            ],
            const SizedBox(height: 24),
            Text('Fields', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            ..._fields.asMap().entries.map((e) {
              final i = e.key;
              final f = e.value;
              return _FieldRow(
                field: f,
                index: i,
                onPickDate: () => _pickDate(f),
                onRemove: () => setState(() {
                  f.key.dispose();
                  f.value.dispose();
                  _fields.removeAt(i);
                }),
              );
            }),
            TextButton.icon(
              onPressed: _addField,
              icon: const Icon(Icons.add),
              label: const Text('Add Field'),
            ),
            // ── Unmatched OCR text ────────────────────────────────────────
            if (_rawOcrLines.isNotEmpty) ...[
              const Divider(height: 32),
              Row(
                children: [
                  const Icon(Icons.text_snippet_outlined, size: 16),
                  const SizedBox(width: 6),
                  Text('Detected Text',
                      style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(width: 6),
                  Text('(tap to copy to a field)',
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _rawOcrLines.map((line) {
                  return ActionChip(
                    label: Text(line,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    onPressed: () => _showRawLineOptions(line),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({
    required this.field,
    required this.index,
    required this.onPickDate,
    required this.onRemove,
  });

  final _Field field;
  final int index;
  final VoidCallback onPickDate;
  final VoidCallback onRemove;

  String? _validate(String? v) {
    if (v == null || v.isEmpty) return null;
    final pattern = field.regex;
    if (pattern == null) return null;
    if (!RegExp(pattern).hasMatch(v)) return 'Invalid format';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isDate = field.type == FieldType.date;
    final regex = field.regex;
    final isNumeric = !isDate &&
        (field.type == FieldType.number ||
            (regex != null &&
                !regex.contains('A-Z') &&
                !regex.contains('a-z') &&
                regex.contains('0-9')));

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: field.readOnlyKey
                ? Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      field.key.text,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  )
                : TextFormField(
                    controller: field.key,
                    decoration: const InputDecoration(
                      labelText: 'Field Name',
                      isDense: true,
                    ),
                  ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: TextFormField(
              controller: field.value,
              readOnly: isDate,
              maxLines: 2,
              minLines: 1,
              keyboardType: isDate
                  ? TextInputType.none
                  : isNumeric
                      ? TextInputType.number
                      : TextInputType.text,
              onTap: isDate ? onPickDate : null,
              validator: _validate,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              decoration: InputDecoration(
                labelText: 'Value',
                isDense: true,
                suffixIcon: isDate
                    ? const Icon(Icons.calendar_today, size: 16)
                    : field.sensitive
                        ? const Icon(Icons.lock_outline, size: 16)
                        : null,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.remove_circle_outline, size: 20),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}

class _SideThumb extends StatelessWidget {
  const _SideThumb({
    required this.label,
    required this.path,
    required this.onTap,
    required this.onRemove,
  });

  final String label;
  final String path;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: EncryptedImage(
                    path: path,
                    height: 90,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
                Positioned(
                  top: 4,
                  right: 4,
                  child: GestureDetector(
                    onTap: onRemove,
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Colors.black54,
                        shape: BoxShape.circle,
                      ),
                      padding: const EdgeInsets.all(2),
                      child: const Icon(Icons.close,
                          color: Colors.white, size: 16),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(label,
                style: Theme.of(context).textTheme.labelSmall,
                textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _MonthYearPickerDialog extends StatefulWidget {
  const _MonthYearPickerDialog({
    required this.initialMonth,
    required this.initialYear,
  });

  final int initialMonth;
  final int initialYear;

  @override
  State<_MonthYearPickerDialog> createState() => _MonthYearPickerDialogState();
}

class _MonthYearPickerDialogState extends State<_MonthYearPickerDialog> {
  late int _month;
  late int _year;

  static const _monthLabels = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  @override
  void initState() {
    super.initState();
    _month = widget.initialMonth;
    _year = widget.initialYear;
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final years = List.generate(21, (i) => now.year + i);

    return AlertDialog(
      title: const Text('Expiry Date'),
      content: Row(
        children: [
          Expanded(
            child: DropdownButton<int>(
              value: _month,
              isExpanded: true,
              items: List.generate(
                12,
                (i) => DropdownMenuItem(
                  value: i + 1,
                  child: Text(_monthLabels[i]),
                ),
              ),
              onChanged: (v) => setState(() => _month = v!),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: DropdownButton<int>(
              value: _year,
              isExpanded: true,
              items: years
                  .map((y) => DropdownMenuItem(value: y, child: Text('$y')))
                  .toList(),
              onChanged: (v) => setState(() => _year = v!),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, (_month, _year)),
          child: const Text('OK'),
        ),
      ],
    );
  }
}

extension _IndexedMap<T> on Iterable<T> {
  Iterable<R> mapIndexed<R>(R Function(int i, T e) f) sync* {
    var i = 0;
    for (final e in this) {
      yield f(i++, e);
    }
  }
}
