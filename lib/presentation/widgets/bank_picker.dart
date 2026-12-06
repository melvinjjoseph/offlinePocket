import 'package:flutter/material.dart';
import '../../core/banks/bank_registry.dart';
import 'bank_logo.dart';

/// Searchable list of bundled banks. Returns the chosen bank code, `''` for
/// "Other / none", or null when dismissed.
Future<String?> showBankPicker(
  BuildContext context,
  BankRegistry registry, {
  String? current,
}) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _BankPickerSheet(registry: registry, current: current),
    );

class _BankPickerSheet extends StatefulWidget {
  const _BankPickerSheet({required this.registry, this.current});

  final BankRegistry registry;
  final String? current;

  @override
  State<_BankPickerSheet> createState() => _BankPickerSheetState();
}

class _BankPickerSheetState extends State<_BankPickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final banks = q.isEmpty
        ? widget.registry.all
        : widget.registry.all
            .where((b) =>
                b.name.toLowerCase().contains(q) || b.code.contains(q))
            .toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              autofocus: false,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search banks',
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: ListView(
              controller: scroll,
              children: [
                for (final b in banks)
                  ListTile(
                    leading: SizedBox(
                      width: 36,
                      height: 36,
                      child: Center(child: BankLogo(bankCode: b.code, size: 32)),
                    ),
                    title: Text(b.name),
                    trailing: b.code == widget.current
                        ? const Icon(Icons.check)
                        : null,
                    onTap: () => Navigator.pop(context, b.code),
                  ),
                ListTile(
                  leading: const SizedBox(
                      width: 36, child: Icon(Icons.account_balance_outlined)),
                  title: const Text('Other / none'),
                  onTap: () => Navigator.pop(context, ''),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
