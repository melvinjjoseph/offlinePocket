import 'package:drift/drift.dart';

@DataClassName('CardRow')
class CardEntriesTable extends Table {
  TextColumn get id => text()();
  TextColumn get category => text()(); // CardCategory.name
  TextColumn get label => text()();
  IntColumn get createdAt => integer()();
  // Nullable so the v4->v5 migration can add it; backfilled to createdAt and
  // always written explicitly by the repository thereafter.
  IntColumn get updatedAt => integer().nullable()();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  TextColumn get frontImagePath => text().nullable()();
  TextColumn get backImagePath => text().nullable()();
  // v7: issuing bank code (see assets/banks/banks.json). Null = unknown.
  TextColumn get bankCode => text().nullable()();

  @override
  String get tableName => 'card_entries';

  @override
  Set<Column> get primaryKey => {id};
}
