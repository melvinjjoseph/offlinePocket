import 'document_field.dart';

class CardEntry {
  final String id;
  final String category; // matches CategoryConfig.id
  final String label;
  final List<DocumentField> fields;
  final DateTime createdAt;

  /// Last time this card's data changed on this device. Drives the
  /// "changed since last backup" nudge. Defaults to [createdAt] for callers
  /// (add form, backup deserialization) that don't track edits themselves —
  /// the repository is the authority and stamps the real value on write.
  final DateTime updatedAt;

  /// Whether the user has pinned this card to the dashboard's Favorites row.
  final bool isFavorite;

  /// Issuing bank, as a code from the bundled bank list (e.g. `hdfc`,
  /// `amex`). Null when unknown — the card then shows no bank logo.
  final String? bankCode;

  final String? frontImagePath;
  final String? backImagePath;

  CardEntry({
    required this.id,
    required this.category,
    required this.label,
    required this.fields,
    required this.createdAt,
    DateTime? updatedAt,
    this.isFavorite = false,
    this.bankCode,
    this.frontImagePath,
    this.backImagePath,
  }) : updatedAt = updatedAt ?? createdAt;

  /// True when this card has been added or edited since the last successful
  /// backup export. A null [lastBackupAt] means no backup has ever been made,
  /// so every card is considered unprotected.
  bool needsBackup(DateTime? lastBackupAt) =>
      lastBackupAt == null || updatedAt.isAfter(lastBackupAt);
}
