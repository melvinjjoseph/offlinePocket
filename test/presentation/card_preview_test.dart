import 'package:flutter_test/flutter_test.dart';
import 'package:offline_pocket/domain/entities/card_entry.dart';
import 'package:offline_pocket/domain/entities/document_field.dart';
import 'package:offline_pocket/presentation/widgets/vault_widgets.dart';

DocumentField f(String k, String v, {bool s = false}) =>
    DocumentField(key: k, value: v, type: FieldType.text, isSensitive: s);

CardEntry card(List<DocumentField> fields) => CardEntry(
    id: 'c1', category: 'creditCard', label: 'X', fields: fields, createdAt: DateTime(2026));

void main() {
  test('cardPreviewLine never shows PIN', () {
    final line = cardPreviewLine(card([
      f('Card Number', '', s: true),
      f('PIN', '4321', s: true),
      f('Cardholder Name', 'M J'),
    ]));
    expect(line, 'M J');
    expect(line.contains('4321'), isFalse);
  });

  test('field-count fallback excludes PIN', () {
    expect(cardPreviewLine(card([f('PIN', '4321', s: true)])), '0 fields');
  });
}
