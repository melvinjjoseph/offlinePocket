import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_pocket/core/crypto/crypto_service.dart';
import 'package:offline_pocket/core/keystore/keystore_service.dart';
import 'package:offline_pocket/data/local/db/app_database.dart';
import 'package:offline_pocket/data/repositories/card_repository_impl.dart';
import 'package:offline_pocket/domain/entities/card_entry.dart';
import 'package:offline_pocket/domain/entities/document_field.dart';

class FakeKeystore extends KeystoreService {
  @override
  Future<String> getOrCreateKey() async => 'ab' * 32;
}

void main() {
  late AppDatabase db;
  late CardRepositoryImpl repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = CardRepositoryImpl(db, CryptoService(), FakeKeystore());
  });
  tearDown(() => db.close());

  CardEntry card({String? bankCode}) => CardEntry(
        id: 'c1',
        category: 'creditCard',
        label: 'HDFC',
        createdAt: DateTime(2026),
        bankCode: bankCode,
        fields: const [
          DocumentField(key: 'Card Number', value: '4111', type: FieldType.masked, isSensitive: true),
        ],
      );

  test('schema version is 7', () => expect(db.schemaVersion, 7));

  test('bankCode round-trips through save and getById', () async {
    await repo.save(card(bankCode: 'hdfc'));
    expect((await repo.getById('c1'))!.bankCode, 'hdfc');
  });

  test('setBankCode updates and clears', () async {
    await repo.save(card());
    expect((await repo.getById('c1'))!.bankCode, isNull);
    await repo.setBankCode('c1', 'icic');
    expect((await repo.getById('c1'))!.bankCode, 'icic');
    await repo.setBankCode('c1', null);
    expect((await repo.getById('c1'))!.bankCode, isNull);
  });

  test('update keeps bankCode', () async {
    await repo.save(card(bankCode: 'utib'));
    await repo.update(card(bankCode: 'utib'));
    expect((await repo.getById('c1'))!.bankCode, 'utib');
  });
}
