import 'entities/card_entry.dart';
import 'entities/document_field.dart';

/// The PIN is stored as an ordinary encrypted field under this key. It must
/// never leave the card detail screen: every egress path and every preview
/// goes through [CardFieldsX.fieldsExcludingPin] instead of `card.fields`.
const String kPinFieldKey = 'PIN';

/// Categories that may carry a PIN.
const Set<String> kPinCategories = {'creditCard', 'debitCard', 'prepaidCard'};

/// PIN validation: 4–6 digits.
const String kPinRegex = r'^[0-9]{4,6}$';

bool isPinField(DocumentField f) =>
    f.key.trim().toUpperCase() == kPinFieldKey;

extension CardFieldsX on CardEntry {
  /// All fields except the PIN. Use for sharing, mini-vault, previews.
  List<DocumentField> get fieldsExcludingPin =>
      fields.where((f) => !isPinField(f)).toList();

  /// The card's "primary number": first sensitive field with ≥12 digits,
  /// else the first sensitive field. Never the PIN.
  DocumentField? get primaryNumberField {
    final safe = fieldsExcludingPin;
    return safe
            .where((f) =>
                f.isSensitive &&
                f.value.replaceAll(RegExp(r'\D'), '').length >= 12)
            .firstOrNull ??
        safe.where((f) => f.isSensitive && f.value.isNotEmpty).firstOrNull;
  }

  bool get hasPin => fields.any((f) => isPinField(f) && f.value.isNotEmpty);
}

/// Fields shown on screen: the PIN only when the user has turned on
/// "Store card PINs". Hiding never deletes — the stored value is untouched.
List<DocumentField> visibleFields(CardEntry card, {required bool storePins}) =>
    storePins ? card.fields : card.fieldsExcludingPin;

/// A copy of [card] with the PIN field removed (used when the user chooses
/// to delete stored PINs).
CardEntry withoutPin(CardEntry card) => CardEntry(
      id: card.id,
      category: card.category,
      label: card.label,
      fields: card.fieldsExcludingPin,
      createdAt: card.createdAt,
      updatedAt: card.updatedAt,
      isFavorite: card.isFavorite,
      bankCode: card.bankCode,
      frontImagePath: card.frontImagePath,
      backImagePath: card.backImagePath,
    );

/// Masked PIN display: fixed width, so neither digits nor length leak.
String maskPin(String value) => '••••';
