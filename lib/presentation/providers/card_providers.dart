import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/crypto/crypto_service.dart';
import '../../core/keystore/keystore_service.dart';
import '../../core/services/backup_service.dart';
import '../../core/services/image_service.dart';
import '../../data/local/db/app_database.dart';
import '../../data/repositories/card_repository_impl.dart';
import '../../domain/card_fields.dart';
import '../../domain/entities/card_entry.dart';
import '../../domain/repositories/card_repository.dart';
import 'bank_detect_provider.dart';
import 'settings_provider.dart';

final cryptoServiceProvider = Provider<CryptoService>((ref) => CryptoService());
final keystoreServiceProvider = Provider<KeystoreService>((ref) => KeystoreService());
final imageServiceProvider = Provider<ImageService>((ref) =>
    ImageService(ref.read(cryptoServiceProvider), ref.read(keystoreServiceProvider)));
final backupServiceProvider = Provider<BackupService>(
    (ref) => BackupService(ref.read(cryptoServiceProvider)));

final databaseProvider = Provider<AppDatabase>((ref) => AppDatabase.create());

final cardRepositoryProvider = FutureProvider<CardRepository>((ref) async {
  final db = ref.read(databaseProvider);
  return CardRepositoryImpl(
    db,
    ref.read(cryptoServiceProvider),
    ref.read(keystoreServiceProvider),
  );
});

class CardsNotifier extends AsyncNotifier<List<CardEntry>> {
  @override
  Future<List<CardEntry>> build() async {
    final repo = await ref.watch(cardRepositoryProvider.future);
    final cards = await repo.getAll();
    await _enablePinsForLegacyCards(cards);
    return cards;
  }

  /// Cards saved before 3.4 may already carry a hand-made "PIN" field. With
  /// the setting defaulting off it would silently vanish, so turn the
  /// setting on once for those users (they can still switch it off).
  Future<void> _enablePinsForLegacyCards(List<CardEntry> cards) async {
    final settings = ref.read(settingsProvider.notifier);
    if (shouldAutoEnablePins(cards,
        userHasChosen: await settings.storePinsChosen())) {
      await settings.setStorePins(true);
    }
  }

  Future<void> save(CardEntry card) async {
    final repo = await ref.read(cardRepositoryProvider.future);
    await repo.save(card);
    ref.invalidateSelf();
  }

  Future<void> updateCard(CardEntry card) async {
    final repo = await ref.read(cardRepositoryProvider.future);
    await repo.update(card);
    ref.invalidateSelf();
  }

  Future<void> delete(String id) async {
    final repo = await ref.read(cardRepositoryProvider.future);
    await repo.delete(id);
    ref.invalidateSelf();
  }

  Future<void> toggleFavorite(String id) async {
    final repo = await ref.read(cardRepositoryProvider.future);
    final current = state.valueOrNull?.where((c) => c.id == id).firstOrNull;
    await repo.setFavorite(id, !(current?.isFavorite ?? false));
    ref.invalidateSelf();
  }

  Future<void> setBankCode(String id, String? code) async {
    final repo = await ref.read(cardRepositoryProvider.future);
    await repo.setBankCode(id, code);
    ref.invalidateSelf();
  }

  /// Deletes the stored PIN from every card that has one. Returns how many
  /// cards were changed.
  Future<int> removeAllPins() async {
    final repo = await ref.read(cardRepositoryProvider.future);
    final withPin = (await repo.getAll()).where((c) => c.hasPin).toList();
    for (final c in withPin) {
      await repo.update(withoutPin(c));
    }
    ref.invalidateSelf();
    return withPin.length;
  }

  /// Irreversible: removes all cards, scanned images, and the encryption key.
  Future<void> purgeAll() async {
    final repo = await ref.read(cardRepositoryProvider.future);
    await repo.purgeAll();
    // A fresh vault should offer the one-time bank detection again.
    await ref.read(bankDetectDoneProvider.notifier).reset();
    ref.invalidateSelf();
  }
}

final cardsNotifierProvider =
    AsyncNotifierProvider<CardsNotifier, List<CardEntry>>(CardsNotifier.new);
