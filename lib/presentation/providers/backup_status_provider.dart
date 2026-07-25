import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/entities/card_entry.dart';
import 'card_providers.dart';

/// Timestamp of the last successful backup export, persisted in
/// SharedPreferences (non-sensitive — it reveals nothing about the vault's
/// contents, only when a backup was last taken). Null means no backup has
/// ever been made on this device.
class LastBackupNotifier extends Notifier<DateTime?> {
  static const _key = 'last_backup_at_ms';

  @override
  DateTime? build() {
    _load();
    return null;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final ms = prefs.getInt(_key);
    if (ms != null) state = DateTime.fromMillisecondsSinceEpoch(ms);
  }

  /// Record that a backup just completed. Called from the export flow only —
  /// restore deliberately does not bump this, since a restore skips cards
  /// already on the device and would otherwise mask genuinely-unsaved ones.
  Future<void> record() async {
    final now = DateTime.now();
    state = now;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_key, now.millisecondsSinceEpoch);
  }
}

final lastBackupAtProvider =
    NotifierProvider<LastBackupNotifier, DateTime?>(LastBackupNotifier.new);

/// Snapshot of how the current vault relates to the last backup.
class BackupStatus {
  /// Cards added or edited since the last successful backup.
  final int unsyncedCount;

  /// Whether a backup has ever been taken on this device.
  final bool everBackedUp;

  const BackupStatus({required this.unsyncedCount, required this.everBackedUp});

  bool get isUpToDate => unsyncedCount == 0;
}

/// Derived count of cards that need backing up. Watches both the vault and the
/// last-backup timestamp so any add/edit/export refreshes the nudge live.
final backupStatusProvider = Provider<BackupStatus>((ref) {
  final lastBackup = ref.watch(lastBackupAtProvider);
  final cards =
      ref.watch(cardsNotifierProvider).valueOrNull ?? const <CardEntry>[];
  final unsynced = cards.where((c) => c.needsBackup(lastBackup)).length;
  return BackupStatus(
    unsyncedCount: unsynced,
    everBackedUp: lastBackup != null,
  );
});
