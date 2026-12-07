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

  /// The card's "primary number": first sensitive field with ≥12 digits.
  /// Non-payment cards (IDs, passports) fall back to the first sensitive
  /// field; payment cards don't, so a card with no number never offers its
  /// CVV as "the number". Never the PIN.
  DocumentField? get primaryNumberField {
    final safe = fieldsExcludingPin;
    final long = safe
        .where((f) =>
            f.isSensitive &&
            f.value.replaceAll(RegExp(r'\D'), '').length >= 12)
        .firstOrNull;
    if (long != null || kPinCategories.contains(category)) return long;
    return safe.where((f) => f.isSensitive && f.value.isNotEmpty).firstOrNull;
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

/// A PIN is always handled as sensitive (masked, auto-clearing copy), even
/// if a pre-3.4 card saved a hand-made "PIN" field as non-sensitive.
bool isSensitiveField(DocumentField f) => f.isSensitive || isPinField(f);

/// Opening the editor would show the PIN in plain text, so it needs the same
/// fresh check as revealing it — but only while PINs are shown at all.
bool editNeedsPinAuth(CardEntry card, {required bool storePins}) =>
    storePins && card.hasPin;

/// Users who added their own "PIN" field before 3.4 would otherwise see it
/// vanish (the setting defaults off). Turn the setting on for them once,
/// unless they've already chosen.
bool shouldAutoEnablePins(List<CardEntry> cards, {required bool userHasChosen}) =>
    !userHasChosen && cards.any((c) => c.hasPin);
