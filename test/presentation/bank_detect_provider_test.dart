import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_pocket/core/banks/bank_registry.dart';
import 'package:offline_pocket/domain/entities/card_entry.dart';
import 'package:offline_pocket/domain/entities/document_field.dart';
import 'package:offline_pocket/presentation/providers/bank_detect_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

CardEntry card(String id, String category, String number, {String? bank}) => CardEntry(
      id: id,
      category: category,
      label: id,
      createdAt: DateTime(2026),
      bankCode: bank,
      fields: [DocumentField(key: 'Number', value: number, type: FieldType.masked, isSensitive: true)],
    );

void main() {
  dataVersionTests();
  TestWidgetsFlutterBinding.ensureInitialized();
  final registry = BankRegistry(
      const [Bank(code: 'hdfc', name: 'HDFC Bank'), Bank(code: 'amex', name: 'American Express')],
      const {'411111': 'hdfc', '37': 'amex'});

  test('candidates: payment cards without a bank, paired with detection', () {
    final result = detectionCandidates([
      card('a', 'creditCard', '4111 1111 1111 1111'),
      card('b', 'debitCard', '9999 9999 9999 9999'),
      card('c', 'creditCard', '3782 822463 10005', bank: 'amex'),
      card('d', 'passport', '4111111111111111'),
      card('e', 'prepaidCard', '378282246310005'),
    ], registry);
    expect(result.map((r) => (r.$1.id, r.$2?.code)).toList(),
        [('a', 'hdfc'), ('b', null), ('e', 'amex')]);
  });

  test('done flag defaults false, markDone persists, reset clears', () async {
    SharedPreferences.setMockInitialValues({});
    final c1 = ProviderContainer();
    c1.listen(bankDetectDoneProvider, (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(c1.read(bankDetectDoneProvider), isFalse);
    await c1.read(bankDetectDoneProvider.notifier).markDone();

    final c2 = ProviderContainer();
    c2.listen(bankDetectDoneProvider, (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(c2.read(bankDetectDoneProvider), isTrue);

    await c2.read(bankDetectDoneProvider.notifier).reset();
    final c3 = ProviderContainer();
    c3.listen(bankDetectDoneProvider, (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(c3.read(bankDetectDoneProvider), isFalse);
  });
}

void dataVersionTests() {
  test('a pass completed on older bank data is offered again', () async {
    // v3.4.0 builds stored a plain bool.
    SharedPreferences.setMockInitialValues({'bank_detect_done': true});
    final c = ProviderContainer();
    c.listen(bankDetectDoneProvider, (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(c.read(bankDetectDoneProvider), isFalse);

    await c.read(bankDetectDoneProvider.notifier).markDone();
    final c2 = ProviderContainer();
    c2.listen(bankDetectDoneProvider, (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(c2.read(bankDetectDoneProvider), isTrue);
  });
}
