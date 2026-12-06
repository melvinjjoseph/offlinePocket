import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/app_providers.dart';
import '../../providers/bank_detect_provider.dart';
import '../../providers/card_providers.dart';
import '../../widgets/bank_logo.dart';
import '../../widgets/bank_picker.dart';

/// One-time review: detect banks for existing payment cards, let the user
/// confirm / change / skip each, then save. Saving marks the pass done so
/// it is never offered again; backing out does not.
class BankDetectScreen extends ConsumerStatefulWidget {
  const BankDetectScreen({super.key});

  @override
  ConsumerState<BankDetectScreen> createState() => _BankDetectScreenState();
}

class _BankDetectScreenState extends ConsumerState<BankDetectScreen> {
  /// cardId → chosen bank code; null = skip.
  Map<String, String?>? _picks;
  bool _saving = false;

  Future<void> _save() async {
    setState(() => _saving = true);
    final notifier = ref.read(cardsNotifierProvider.notifier);
    for (final e in _picks!.entries) {
      if (e.value != null) await notifier.setBankCode(e.key, e.value);
    }
    await ref.read(bankDetectDoneProvider.notifier).markDone();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final registry = ref.watch(bankRegistryProvider).valueOrNull;
    final cards = ref.watch(cardsNotifierProvider).valueOrNull;
    if (registry == null || cards == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final candidates = detectionCandidates(cards, registry);
    final matched = candidates.where((c) => c.$2 != null).toList();
    final unmatched = candidates.length - matched.length;
    _picks ??= {for (final c in matched) c.$1.id: c.$2!.code};

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detect banks'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: const Text('Save'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          if (matched.isEmpty)
            const ListTile(
                title: Text('No banks could be matched automatically.')),
          for (final c in matched)
            ListTile(
              leading: SizedBox(
                width: 40,
                child: Center(
                  child: _picks![c.$1.id] == null
                      ? const Icon(Icons.remove_circle_outline)
                      : BankLogo(
                          bankCode: _picks![c.$1.id], size: 30, badge: true),
                ),
              ),
              title: Text(c.$1.label),
              subtitle: Text(
                  registry.byCode(_picks![c.$1.id])?.name ?? 'Skipped'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: () async {
                      final code = await showBankPicker(context, registry,
                          current: _picks![c.$1.id]);
                      if (code == null) return;
                      setState(() =>
                          _picks![c.$1.id] = code.isEmpty ? null : code);
                    },
                    child: const Text('Change'),
                  ),
                  IconButton(
                    tooltip: _picks![c.$1.id] == null ? 'Use match' : 'Skip',
                    icon: Icon(_picks![c.$1.id] == null
                        ? Icons.undo
                        : Icons.close),
                    onPressed: () => setState(() => _picks![c.$1.id] =
                        _picks![c.$1.id] == null ? c.$2!.code : null),
                  ),
                ],
              ),
            ),
          if (unmatched > 0)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                '$unmatched card${unmatched == 1 ? '' : 's'} couldn\'t be matched — set ${unmatched == 1 ? 'it' : 'them'} when editing.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}
