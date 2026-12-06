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
  pinVisibilityTests();
  pinMaskTests();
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

void pinVisibilityTests() {
  final c = card([f('Card Number', '4111', s: true), f('PIN', '2468', s: true)]);

  test('visibleFields hides PIN when storePins is false', () {
    expect(visibleFields(c, storePins: false).map((x) => x.key), ['Card Number']);
  });

  test('visibleFields shows PIN when storePins is true', () {
    expect(visibleFields(c, storePins: true).map((x) => x.key), ['Card Number', 'PIN']);
  });

  test('hide then show keeps the PIN value', () {
    visibleFields(c, storePins: false);
    final pin = visibleFields(c, storePins: true).firstWhere(isPinField);
    expect(pin.value, '2468');
  });

  test('withoutPin strips only the PIN', () {
    final stripped = withoutPin(c);
    expect(stripped.fields.map((x) => x.key), ['Card Number']);
    expect(stripped.id, c.id);
  });
}

void pinMaskTests() {
  test('maskPin hides every digit and the length', () {
    expect(maskPin('123456'), '••••');
    expect(maskPin('1234'), '••••');
  });
}
