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
  reviewFixTests();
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

void reviewFixTests() {
  test('payment card with empty number has no primary number (never the CVV)', () {
    final c = card([f('Card Number', '', s: true), f('CVV', '123', s: true)]);
    expect(c.primaryNumberField, isNull);
  });

  test('non-payment card still falls back to first sensitive field', () {
    final p = CardEntry(id: 'p', category: 'passport', label: 'P', createdAt: DateTime(2026),
        fields: [f('Passport Number', 'A1234567', s: true)]);
    expect(p.primaryNumberField?.key, 'Passport Number');
  });

  test('editing a card with a stored PIN needs a fresh check only while PINs are shown', () {
    final withPin = card([f('PIN', '1234', s: true)]);
    expect(editNeedsPinAuth(withPin, storePins: true), isTrue);
    expect(editNeedsPinAuth(withPin, storePins: false), isFalse);
    expect(editNeedsPinAuth(card([f('CVV', '1', s: true)]), storePins: true), isFalse);
  });

  test('auto-enable PINs when a pre-3.4 card already has a PIN and the user never chose', () {
    final legacy = [card([f('pin', '1234')])];
    expect(shouldAutoEnablePins(legacy, userHasChosen: false), isTrue);
    expect(shouldAutoEnablePins(legacy, userHasChosen: true), isFalse);
    expect(shouldAutoEnablePins([card([f('CVV', '1')])], userHasChosen: false), isFalse);
  });

  test('a PIN is treated as sensitive even if saved as non-sensitive', () {
    expect(isSensitiveField(f('pin', '1234')), isTrue);
    expect(isSensitiveField(f('Cardholder Name', 'M J')), isFalse);
    expect(isSensitiveField(f('CVV', '123', s: true)), isTrue);
  });
}
