import 'package:flutter_test/flutter_test.dart';
import 'package:offline_pocket/domain/card_fields.dart';
import 'package:offline_pocket/domain/entities/card_entry.dart';
import 'package:offline_pocket/domain/entities/document_field.dart';

DocumentField f(String k, String v, {bool s = false}) =>
    DocumentField(key: k, value: v, type: FieldType.text, isSensitive: s);

CardEntry card(List<DocumentField> fields) => CardEntry(
    id: 'c1',
    category: 'creditCard',
    label: 'HDFC Regalia',
    fields: fields,
    createdAt: DateTime(2026));

void main() {
  test('fieldsExcludingPin drops PIN regardless of case', () {
    final c = card([f('Card Number', '4111', s: true), f('pin', '1234', s: true), f('CVV', '123', s: true)]);
    expect(c.fieldsExcludingPin.map((x) => x.key), ['Card Number', 'CVV']);
  });

  test('primaryNumberField picks card number not PIN', () {
    final c = card([f('PIN', '1234', s: true), f('Card Number', '4111 1111 1111 1111', s: true)]);
    expect(c.primaryNumberField?.key, 'Card Number');
  });

  test('primaryNumberField null when only PIN is sensitive', () {
    final c = card([f('PIN', '1234', s: true), f('Cardholder Name', 'M J')]);
    expect(c.primaryNumberField, isNull);
  });

  test('hasPin true only with a non-empty PIN', () {
    expect(card([f('PIN', '1234', s: true)]).hasPin, isTrue);
    expect(card([f('PIN', '', s: true)]).hasPin, isFalse);
    expect(card([f('CVV', '123', s: true)]).hasPin, isFalse);
  });
}
