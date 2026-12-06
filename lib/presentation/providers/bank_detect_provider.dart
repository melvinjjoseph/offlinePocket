import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/banks/bank_registry.dart';
import '../../domain/card_fields.dart';
import '../../domain/entities/card_entry.dart';

/// Whether the user has completed the one-time "Detect banks for my existing
/// cards" pass. Once true the action is never offered again (Purge All Data
/// resets it). Non-sensitive, so it lives in SharedPreferences.
class BankDetectDoneNotifier extends Notifier<bool> {
  static const _key = 'bank_detect_done';

  @override
  bool build() {
    _load();
    // Hidden until the stored value is known, so the entry never flashes.
    return true;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getBool(_key) ?? false;
  }

  Future<void> markDone() async {
    state = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, true);
  }

  Future<void> reset() async {
    state = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}

final bankDetectDoneProvider =
    NotifierProvider<BankDetectDoneNotifier, bool>(BankDetectDoneNotifier.new);

/// Payment cards that have no bank yet, each paired with what detection
/// found for it (null = no match; the user can set it when editing).
List<(CardEntry, Bank?)> detectionCandidates(
  List<CardEntry> cards,
  BankRegistry registry,
) =>
    [
      for (final c in cards)
        if (kPinCategories.contains(c.category) && c.bankCode == null)
          (
            c,
            c.primaryNumberField == null
                ? null
                : registry.detect(c.primaryNumberField!.value),
          ),
    ];
