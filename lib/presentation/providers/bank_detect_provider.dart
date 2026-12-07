import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/banks/bank_registry.dart';
import '../../domain/card_fields.dart';
import '../../domain/entities/card_entry.dart';

/// Bump whenever assets/banks/bins.json is regenerated with materially
/// better coverage, so users who already ran detection are offered it again.
/// 1 = 2020 prefix data (v3.4.0), 2 = 2025 data incl. RuPay.
const int kBankDataVersion = 2;

/// Whether the user has completed the one-time "Detect banks for my existing
/// cards" pass on the current bank data. Once true the action is hidden
/// until the data improves (Purge All Data also resets it). Stored as the
/// data version the pass ran on; non-sensitive, so SharedPreferences.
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
    final stored = prefs.get(_key);
    // v3.4.0 wrote a bool: that pass ran on data version 1.
    final version = stored is int ? stored : (stored == true ? 1 : 0);
    state = version >= kBankDataVersion;
  }

  Future<void> markDone() async {
    state = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_key, kBankDataVersion);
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
