import 'package:flutter_test/flutter_test.dart';
import 'package:offline_pocket/core/services/share_text.dart';
import 'package:offline_pocket/domain/entities/card_entry.dart';
import 'package:offline_pocket/domain/entities/document_field.dart';

DocumentField f(String k, String v, {bool s = false}) =>
    DocumentField(key: k, value: v, type: FieldType.text, isSensitive: s);

final hdfc = CardEntry(
  id: 'c1',
  category: 'creditCard',
  label: 'HDFC Regalia',
  createdAt: DateTime(2026),
  fields: [
    f('Card Number', '4111-1111 1111 1111', s: true),
    f('Cardholder Name', 'M JOSEPH'),
    f('Expiry Date', '08/29'),
    f('CVV', '123', s: true),
    f('PIN', '9876', s: true),
  ],
);

void main() {
  test('full text keeps the existing format and drops PIN', () {
    expect(
      buildFullShareText(hdfc, 'Credit Card'),
      'Credit Card — HDFC Regalia\n'
      '${'─' * 32}\n'
      'Card Number: 4111-1111 1111 1111\n'
      'Cardholder Name: M JOSEPH\n'
      'Expiry Date: 08/29\n'
      'CVV: 123\n'
      '\n'
      'Shared from OfflinePocket',
    );
  });

  test('number only strips spaces and dashes', () {
    expect(buildNumberOnlyText(hdfc), '4111111111111111');
  });

  test('number only for ID uses ID number', () {
    final passport = CardEntry(
        id: 'p', category: 'passport', label: 'Passport', createdAt: DateTime(2026),
        fields: [f('Passport Number', 'A1234567', s: true), f('Full Name', 'M J')]);
    expect(buildNumberOnlyText(passport), 'A1234567');
  });

  test('number only is null with no sensitive value', () {
    final c = CardEntry(id: 'g', category: 'genericId', label: 'G', createdAt: DateTime(2026),
        fields: [f('Full Name', 'M J'), f('PIN', '1234', s: true)]);
    expect(buildNumberOnlyText(c), isNull);
  });

  test('details exclude number and PIN, include CVV', () {
    final d = buildDetailsText(hdfc);
    expect(d, 'HDFC Regalia\nCardholder Name: M JOSEPH\nExpiry Date: 08/29\nCVV: 123');
    expect(d.contains('4111'), isFalse);
    expect(d.contains('PIN'), isFalse);
  });
}
