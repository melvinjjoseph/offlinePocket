import 'package:drift/drift.dart';
import '../app_database.dart';
import '../tables/card_entries_table.dart';
import '../tables/document_fields_table.dart';

part 'cards_dao.g.dart';

@DriftAccessor(tables: [CardEntriesTable, DocumentFieldsTable])
class CardsDao extends DatabaseAccessor<AppDatabase> with _$CardsDaoMixin {
  CardsDao(super.db);

  Future<List<CardRow>> getAllCards() => select(cardEntriesTable).get();

  Future<CardRow?> getCardById(String id) =>
      (select(cardEntriesTable)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<List<FieldRow>> getFieldsForCard(String cardId) =>
      (select(documentFieldsTable)
            ..where((t) => t.cardId.equals(cardId))
            ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
          .get();

  Future<void> upsertCard(CardEntriesTableCompanion card) =>
      into(cardEntriesTable).insertOnConflictUpdate(card);

  /// Flips the favorite flag only — no field re-encryption, and deliberately
  /// does NOT bump [updatedAt]. Favorite state is carried in the backup, so
  /// this leaves the last backup technically stale, but pinning/unpinning is a
  /// routine action and nagging a re-backup for it would be noise. It'll ride
  /// along the next time any real edit refreshes the backup.
  Future<void> setFavorite(String id, bool value) =>
      (update(cardEntriesTable)..where((t) => t.id.equals(id)))
          .write(CardEntriesTableCompanion(isFavorite: Value(value)));

  /// Sets or clears the bank code. Bumps [updatedAt] — the bank is backup
  /// content, so the backup nudge should reflect it.
  Future<void> setBankCode(String id, String? code) =>
      (update(cardEntriesTable)..where((t) => t.id.equals(id))).write(
          CardEntriesTableCompanion(
              bankCode: Value(code),
              updatedAt: Value(DateTime.now().millisecondsSinceEpoch)));

  Future<void> upsertField(DocumentFieldsTableCompanion field) =>
      into(documentFieldsTable).insertOnConflictUpdate(field);

  Future<void> deleteFieldsForCard(String cardId) =>
      (delete(documentFieldsTable)..where((t) => t.cardId.equals(cardId))).go();

  Future<void> deleteCard(String id) async {
    await (delete(documentFieldsTable)..where((t) => t.cardId.equals(id))).go();
    await (delete(cardEntriesTable)..where((t) => t.id.equals(id))).go();
  }

  Future<void> deleteAllCards() async {
    await delete(documentFieldsTable).go();
    await delete(cardEntriesTable).go();
  }
}
