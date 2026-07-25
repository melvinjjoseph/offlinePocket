import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Device-local list of the most recently opened card IDs, newest first.
///
/// Purely a navigation convenience, so it lives in SharedPreferences rather
/// than the encrypted vault — it stores only opaque UUIDs, never card data,
/// and is intentionally not carried in backups (recency is per-device).
class RecentlyOpenedNotifier extends Notifier<List<String>> {
  static const _key = 'recently_opened_card_ids';
  static const _cap = 12;

  @override
  List<String> build() {
    _load();
    return const [];
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getStringList(_key) ?? const [];
  }

  /// Move [id] to the front of the list, de-duplicating and capping length.
  Future<void> markOpened(String id) async {
    final next = [id, ...state.where((e) => e != id)].take(_cap).toList();
    state = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, next);
  }
}

final recentlyOpenedProvider =
    NotifierProvider<RecentlyOpenedNotifier, List<String>>(
        RecentlyOpenedNotifier.new);
