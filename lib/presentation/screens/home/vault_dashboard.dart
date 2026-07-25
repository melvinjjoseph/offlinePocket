import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/app_config.dart';
import '../../../domain/entities/card_entry.dart';
import '../../providers/app_providers.dart';
import '../../providers/auth_provider.dart';
import '../../providers/backup_status_provider.dart';
import '../../providers/card_providers.dart';
import '../../providers/recently_opened_provider.dart';
import '../../providers/theme_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/vault_widgets.dart';
import '../backup/backup_screen.dart';
import '../card_detail/card_detail_screen.dart';
import 'bucket_list_screen.dart';
import 'vault_buckets.dart';

/// The "Vault" tab — the redesigned dashboard (status panel, recently added
/// carousel, category buckets). Owns its own header + inline search.
class VaultDashboard extends ConsumerStatefulWidget {
  const VaultDashboard({super.key});

  @override
  ConsumerState<VaultDashboard> createState() => _VaultDashboardState();
}

class _VaultDashboardState extends ConsumerState<VaultDashboard> {
  bool _isSearching = false;
  String _query = '';
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _stopSearch() {
    setState(() {
      _isSearching = false;
      _query = '';
      _searchController.clear();
    });
  }

  List<CardEntry> _search(List<CardEntry> cards, AppConfig config) {
    final q = _query.toLowerCase();
    return cards.where((card) {
      if (card.label.toLowerCase().contains(q)) return true;
      final cat = config.categoryById(card.category);
      if (cat != null && cat.label.toLowerCase().contains(q)) return true;
      return card.fields.any((f) => f.key.toLowerCase().contains(q));
    }).toList();
  }

  void _openDetail(CardEntry card) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CardDetailScreen(cardId: card.id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cardsAsync = ref.watch(cardsNotifierProvider);
    final config = ref.watch(appConfigProvider).valueOrNull ?? AppConfig.fallback;

    return PopScope(
      canPop: !_isSearching,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _stopSearch();
      },
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _header(context),
            Expanded(
              child: cardsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error: $e')),
                data: (cards) => _isSearching
                    ? _searchResults(cards, config)
                    : _dashboard(cards, config),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---- Header ----------------------------------------------------------

  Widget _header(BuildContext context) {
    final neon = context.neon;
    final scheme = Theme.of(context).colorScheme;
    if (_isSearching) {
      return Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: neon.panelBorder.withValues(alpha: 0.4))),
        ),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: _stopSearch,
            ),
            Expanded(
              child: TextField(
                controller: _searchController,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Search cards…',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            if (_query.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => setState(() {
                  _query = '';
                  _searchController.clear();
                }),
              ),
          ],
        ),
      );
    }

    final themeMode = ref.watch(themeModeProvider);
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: neon.panelBorder.withValues(alpha: 0.4))),
      ),
      child: Row(
        children: [
          Image.asset('assets/icon/logo.png',
              width: 32, height: 32,
              errorBuilder: (_, _, _) =>
                  Icon(Icons.shield_outlined, color: neon.accent, size: 28)),
          const SizedBox(width: 10),
          Text('OfflinePocket',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: neon.accent,
                    fontWeight: FontWeight.w700,
                  )),
          const Spacer(),
          _circleButton(
            icon: Icons.search,
            onTap: () => setState(() => _isSearching = true),
          ),
          const SizedBox(width: 8),
          _circleButton(
            icon: switch (themeMode) {
              ThemeMode.system => Icons.brightness_auto_outlined,
              ThemeMode.light => Icons.light_mode_outlined,
              ThemeMode.dark => Icons.dark_mode_outlined,
            },
            onTap: () => ref.read(themeModeProvider.notifier).cycle(),
            color: scheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }

  Widget _circleButton({required IconData icon, required VoidCallback onTap, Color? color}) {
    final neon = context.neon;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Theme.of(context).colorScheme.surfaceContainer,
          border: Border.all(color: neon.panelBorder),
        ),
        child: Icon(icon, size: 20, color: color ?? neon.accent),
      ),
    );
  }

  // ---- Search results --------------------------------------------------

  Widget _searchResults(List<CardEntry> cards, AppConfig config) {
    if (_query.isEmpty) {
      return _emptyState(Icons.search, 'Search your vault',
          'Find cards by name, category, or field');
    }
    final results = _search(cards, config);
    if (results.isEmpty) {
      return _emptyState(Icons.search_off, 'No results', 'Nothing matches "$_query"');
    }
    final lastBackup = ref.watch(lastBackupAtProvider);
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        for (final card in results)
          VaultCardTile(
            card: card,
            config: config,
            needsBackup: card.needsBackup(lastBackup),
            onTap: () => _openDetail(card),
          ),
      ],
    );
  }

  // ---- Dashboard -------------------------------------------------------

  Widget _dashboard(List<CardEntry> cards, AppConfig config) {
    if (cards.isEmpty) {
      return _emptyState(Icons.add_card_outlined, 'Your vault is empty',
          'Tap + to add your first card');
    }
    final lastBackup = ref.watch(lastBackupAtProvider);
    final status = ref.watch(backupStatusProvider);
    final text = Theme.of(context).textTheme;

    // Favorites, or — as a fallback — the cards opened most recently.
    final favorites = cards.where((c) => c.isFavorite).toList();
    final showingFavorites = favorites.isNotEmpty;
    final feature = showingFavorites
        ? favorites
        : _byRecentlyOpened(cards, ref.watch(recentlyOpenedProvider));

    final orphans =
        cards.where((c) => VaultBucket.forCategory(c.category) == null).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
      children: [
        if (!status.isUpToDate) ...[
          _BackupNudge(
            status: status,
            onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const BackupScreen())),
          ),
          const SizedBox(height: 20),
        ],

        // ---- Categories --------------------------------------------------
        _sectionHeader('CATEGORIES',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration:
                      BoxDecoration(color: context.neon.accent, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
                Text('SECURE',
                    style: text.labelSmall?.copyWith(color: context.neon.accent)),
              ],
            )),
        const SizedBox(height: 12),
        _CategoryTile(
          bucket: VaultBucket.payment,
          cards: cards.where(VaultBucket.payment.contains).toList(),
          large: true,
          onTap: () => _openBucket(VaultBucket.payment),
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _CategoryTile(
                  bucket: VaultBucket.government,
                  cards: cards.where(VaultBucket.government.contains).toList(),
                  onTap: () => _openBucket(VaultBucket.government),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _CategoryTile(
                  bucket: VaultBucket.travel,
                  cards: cards.where(VaultBucket.travel.contains).toList(),
                  onTap: () => _openBucket(VaultBucket.travel),
                ),
              ),
            ],
          ),
        ),
        // Orphan categories still surface so nothing is ever hidden.
        if (orphans.isNotEmpty) ...[
          const SizedBox(height: 12),
          _CategoryTile(
            bucket: null,
            cards: orphans,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) =>
                    const BucketListScreen(bucket: null, orphansOnly: true))),
          ),
        ],

        // ---- Favorites / Recently opened ---------------------------------
        if (feature.isNotEmpty) ...[
          const SizedBox(height: 28),
          _sectionHeader(showingFavorites ? 'FAVORITES' : 'RECENTLY OPENED',
              trailing: TextButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const BucketListScreen(bucket: null))),
                style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                child: Text('VIEW ALL',
                    style: text.labelSmall?.copyWith(color: context.neon.accent)),
              )),
          const SizedBox(height: 12),
          SizedBox(
            height: 168,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: feature.length,
              separatorBuilder: (_, _) => const SizedBox(width: 16),
              itemBuilder: (_, i) => RecentCardVisual(
                card: feature[i],
                config: config,
                needsBackup: feature[i].needsBackup(lastBackup),
                onTap: () => _openDetail(feature[i]),
              ),
            ),
          ),
        ],

        const SizedBox(height: 24),
        const _SessionBar(),
      ],
    );
  }

  /// Resolve recently-opened IDs to live cards, preserving recency order and
  /// dropping any that were since deleted.
  List<CardEntry> _byRecentlyOpened(List<CardEntry> cards, List<String> ids) {
    final byId = {for (final c in cards) c.id: c};
    return [
      for (final id in ids) ?byId[id],
    ];
  }

  void _openBucket(VaultBucket bucket) => Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => BucketListScreen(bucket: bucket)));

  Widget _sectionHeader(String title, {Widget? trailing}) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: Theme.of(context).textTheme.labelMedium),
          ?trailing,
        ],
      );

  Widget _emptyState(IconData icon, String title, String subtitle) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 64, color: scheme.outline),
          const SizedBox(height: 16),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// Discreet dashboard banner shown when cards have changed since the last
/// backup (or none has ever been taken). Taps through to the backup screen.
class _BackupNudge extends StatelessWidget {
  const _BackupNudge({required this.status, required this.onTap});

  final BackupStatus status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    final n = status.unsyncedCount;
    final headline = !status.everBackedUp
        ? 'Your vault has no backup yet'
        : '$n card${n == 1 ? '' : 's'} changed since your last backup';
    final sub = !status.everBackedUp
        ? 'Export an encrypted copy so you can recover it'
        : 'Update your backup to keep it current';

    return Material(
      color: backupWarnColor.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: backupWarnColor.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: [
              Icon(Icons.backup_outlined, color: backupWarnColor, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(headline,
                        style: text.titleSmall
                            ?.copyWith(color: scheme.onSurface)),
                    const SizedBox(height: 2),
                    Text(sub, style: text.labelSmall),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, color: scheme.onSurfaceVariant, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

/// Category tile from the revised dashboard: icon in a rounded square, a count
/// pill, the short name, and a "Updated Nx ago" line. [large] renders the wide
/// hero variant (used for Payments); otherwise it's a compact half-width tile.
/// A null [bucket] is the orphan "Other" group.
class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.bucket,
    required this.cards,
    required this.onTap,
    this.large = false,
  });

  final VaultBucket? bucket;
  final List<CardEntry> cards;
  final VoidCallback onTap;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final neon = context.neon;
    final text = Theme.of(context).textTheme;

    final name = bucket?.shortLabel ?? 'Other';
    final icon = bucket?.icon ?? Icons.folder_outlined;
    final updated = cards.isEmpty
        ? '—'
        : relativeTime(cards
            .map((c) => c.updatedAt)
            .reduce((a, b) => a.isAfter(b) ? a : b));

    return Material(
      color: scheme.surfaceContainer,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: EdgeInsets.all(large ? 20 : 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: neon.panelBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: large ? 52 : 46,
                    height: large ? 52 : 46,
                    decoration: BoxDecoration(
                      color: neon.accent.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(12),
                      border:
                          Border.all(color: neon.accent.withValues(alpha: 0.35)),
                    ),
                    child: Icon(icon, color: neon.accent, size: large ? 26 : 22),
                  ),
                  const Spacer(),
                  Text('${cards.length}',
                      style: (large ? text.headlineSmall : text.titleMedium)
                          ?.copyWith(color: scheme.onSurface)),
                ],
              ),
              SizedBox(height: large ? 28 : 20),
              Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: (large ? text.headlineSmall : text.titleMedium)
                      ?.copyWith(color: scheme.onSurface)),
              const SizedBox(height: 2),
              Text('Updated $updated', style: text.labelSmall),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact "Secure Session Active" status bar with a manual lock control,
/// replacing the old pulsing hero panel.
class _SessionBar extends ConsumerWidget {
  const _SessionBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final neon = context.neon;
    final text = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: neon.panelBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: neon.accentBright,
              boxShadow: neon.glowShadow(),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text('Secure Session Active',
                style: text.titleSmall?.copyWith(color: scheme.onSurface)),
          ),
          TextButton(
            // Flip the auth gate to locked; the router redirects to /auth.
            onPressed: () =>
                ref.read(authStateProvider.notifier).state = false,
            style: TextButton.styleFrom(
              backgroundColor: scheme.surfaceContainerHigh,
              foregroundColor: scheme.onSurface,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            child: Text('LOCK NOW',
                style: text.labelSmall?.copyWith(color: scheme.onSurface)),
          ),
        ],
      ),
    );
  }
}
