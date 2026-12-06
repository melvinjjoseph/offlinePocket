import '../entities/card_entry.dart';

abstract interface class CardRepository {
  Future<List<CardEntry>> getAll();
  Future<CardEntry?> getById(String id);
  Future<void> save(CardEntry card);
  Future<void> update(CardEntry card);
  Future<void> delete(String id);

  /// Pins or unpins a card. Cheap metadata-only write — does not re-encrypt
  /// fields or mark the card as changed since the last backup (pinning is a
  /// routine action, intentionally kept out of the backup nudge).
  Future<void> setFavorite(String id, bool value);

  /// Sets or clears the card's issuing bank. Metadata-only write, like
  /// [setFavorite]; it does not re-encrypt fields.
  Future<void> setBankCode(String id, String? code);

  /// Irreversibly removes every card, all scanned image files, and the
  /// device encryption key. Does not touch exported backup files.
  Future<void> purgeAll();
}
