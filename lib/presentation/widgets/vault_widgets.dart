import 'package:flutter/material.dart';
import '../../core/config/app_config.dart';
import '../../domain/card_fields.dart';
import '../../domain/entities/card_entry.dart';
import '../screens/home/vault_buckets.dart';
import 'bank_logo.dart';
import '../theme/app_theme.dart';

/// Caution amber for the "changed since last backup" marker. Deliberately a
/// hue apart from the cyan accent (which signals good state) and softer than
/// the error red (which signals failure) — this is a nudge, not an alarm.
/// Reads acceptably on both the dark and light surface containers.
const backupWarnColor = Color(0xFFF5A623);

/// A masked one-line preview for a card, safe to show in lists (never reveals
/// a full sensitive value — at most the last 4 digits).
String cardPreviewLine(CardEntry card) {
  // The PIN never appears in previews — not even its last 4 digits.
  final fields = card.fieldsExcludingPin;
  // Prefer a sensitive number-like field (card number, ID number).
  for (final f in fields) {
    if (!f.isSensitive) continue;
    final digits = f.value.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 4) {
      return '•••• •••• •••• ${digits.substring(digits.length - 4)}';
    }
  }
  // Otherwise the first non-sensitive value, if any.
  final plain = fields.where((f) => !f.isSensitive && f.value.isNotEmpty);
  if (plain.isNotEmpty) return plain.first.value;
  return '${fields.length} field${fields.length == 1 ? '' : 's'}';
}

String _brandTag(CardEntry card, CategoryConfig? cat) {
  // Derive from the authoritative category id, not the display label —
  // substring matching mis-tagged "Prepaid Card" as ID (it contains "ID").
  switch (VaultBucket.forCategory(card.category)) {
    case VaultBucket.payment:
      return 'CARD';
    case VaultBucket.government:
      return 'ID';
    case VaultBucket.travel:
      return 'TRAVEL';
    case null:
      final label = cat?.label.toUpperCase() ?? 'CARD';
      return label.length > 8 ? label.substring(0, 8) : label;
  }
}

/// List row used in bucket / search / all-cards lists.
class VaultCardTile extends StatelessWidget {
  const VaultCardTile({
    super.key,
    required this.card,
    required this.config,
    this.onTap,
    this.needsBackup = false,
  });

  final CardEntry card;
  final AppConfig config;
  final VoidCallback? onTap;

  /// When true, a discreet amber dot marks this card as unsaved to a backup.
  final bool needsBackup;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final neon = context.neon;
    final cat = config.categoryById(card.category);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Material(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: neon.panelBorder),
            ),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: scheme.surfaceContainerLowest,
                        border: Border.all(color: neon.panelBorder),
                      ),
                      child: Center(
                        child: BankLogo(
                          bankCode: card.bankCode,
                          size: 30,
                          badge: true,
                          fallback: Icon(
                              cat?.iconData ?? Icons.card_membership_outlined,
                              size: 20,
                              color: neon.accent),
                        ),
                      ),
                    ),
                    if (needsBackup)
                      Positioned(
                        top: -1,
                        right: -1,
                        child: _BackupDot(ringColor: scheme.surfaceContainer),
                      ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(card.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(color: scheme.onSurface)),
                      const SizedBox(height: 2),
                      Text(cardPreviewLine(card),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Horizontally-scrolling card visual used in the "Recently Added" carousel.
/// Small amber dot with a surface-colored ring, used as a corner badge to mark
/// a card as changed since the last backup.
class _BackupDot extends StatelessWidget {
  const _BackupDot({required this.ringColor});

  final Color ringColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        color: backupWarnColor,
        shape: BoxShape.circle,
        border: Border.all(color: ringColor, width: 2),
      ),
    );
  }
}

class RecentCardVisual extends StatelessWidget {
  const RecentCardVisual({
    super.key,
    required this.card,
    required this.config,
    this.onTap,
    this.needsBackup = false,
  });

  final CardEntry card;
  final AppConfig config;
  final VoidCallback? onTap;

  /// When true, a discreet amber dot marks this card as unsaved to a backup.
  final bool needsBackup;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final neon = context.neon;
    final cat = config.categoryById(card.category);
    final text = Theme.of(context).textTheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 280,
        height: 168,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: neon.panelBorder),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 18),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -12,
              bottom: -16,
              child: Icon(cat?.iconData ?? Icons.security,
                  size: 120, color: scheme.onSurface.withValues(alpha: 0.05)),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    BankLogo(
                      bankCode: card.bankCode,
                      size: 26,
                      badge: true,
                      fallback: Icon(cat?.iconData ?? Icons.credit_card,
                          color: neon.accentBright, size: 24),
                    ),
                    Row(
                      children: [
                        if (needsBackup) ...[
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: backupWarnColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Text(_brandTag(card, cat), style: text.labelSmall),
                      ],
                    ),
                  ],
                ),
                const Spacer(),
                Text(cardPreviewLine(card),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.labelMedium?.copyWith(
                        color: scheme.onSurface, letterSpacing: 2)),
                const SizedBox(height: 4),
                Text(card.label.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.labelSmall
                        ?.copyWith(color: scheme.onSurfaceVariant.withValues(alpha: 0.7))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
