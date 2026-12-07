import '../../domain/card_fields.dart';
import '../../domain/entities/card_entry.dart';

/// Pure builders for the text a card is shared as. None of them ever
/// includes the PIN.

/// The original single-message "Share as text" format.
String buildFullShareText(CardEntry card, String categoryLabel) {
  final buf = StringBuffer();
  buf.writeln('$categoryLabel — ${card.label}');
  buf.writeln('─' * 32);
  for (final f in card.fieldsExcludingPin) {
    buf.writeln('${f.key}: ${f.value}');
  }
  buf.writeln();
  buf.write('Shared from OfflinePocket');
  return buf.toString();
}

/// "Send in parts", message 1: the primary number alone — no label, no
/// spaces or dashes — so a long-press copies exactly what a form expects.
/// Null when the card has no sensitive value to send.
String? buildNumberOnlyText(CardEntry card) {
  final primary = card.primaryNumberField;
  if (primary == null) return null;
  final cleaned = primary.value.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
  return cleaned.isEmpty ? null : cleaned;
}

/// "Send in parts", message 2: the label plus every other non-PIN field.
String buildDetailsText(CardEntry card) {
  final primary = card.primaryNumberField;
  final lines = [
    card.label,
    for (final f in card.fieldsExcludingPin)
      if (!identical(f, primary) && f.value.isNotEmpty) '${f.key}: ${f.value}',
  ];
  return lines.join('\n');
}
