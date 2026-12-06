# v3.4.0 — Card PIN, Bank Logos, Send in Parts — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship optional encrypted card PINs, real bank logos with offline detection, and a "Send in parts" share option, without breaking existing backups.

**Architecture:** PIN is an ordinary encrypted `DocumentField` keyed `PIN`, filtered out of every egress path by one domain helper. Bank identity is a new nullable `bankCode` column (DB v7) resolved to bundled SVGs via a `BankRegistry` that also does offline prefix detection. Send in parts is two sequential `SharePlus` calls built from pure text-builder functions.

**Tech Stack:** Flutter 3.44, Riverpod, Drift (SQLCipher), share_plus, local_auth, new: `flutter_svg`.

**Spec:** `docs/superpowers/specs/2026-12-06-pin-bank-logos-split-share-design.md`

## Global Constraints

- Offline-only: no network calls; all logos and detection data are bundled assets.
- Backup `_fileVersion` in `lib/core/services/backup_service.dart` must NOT change. New data = optional keys, defaulted when absent.
- DB schema 6 → 7; migration adds `card_entries.bank_code` (nullable, no backfill).
- PIN: key `PIN`, `FieldType.masked`, `isSensitive: true`, regex `^[0-9]{4,6}$`, payment categories only (`creditCard`, `debitCard`, `prepaidCard`). Not added to `config.json`.
- PIN never appears in: Share as text, Send in parts, mini-vault payload/auto-copy, `cardPreviewLine`, `_HeroCard`, list field counts.
- Setting "Store card PINs" defaults to **off**; SharedPreferences key `setting_store_pins`.
- Existing "Share as text" output is unchanged.
- New share entry title: `Send in parts`; subtitle: `Recommended — easy for the receiver to copy`.
- One-time detection flag: SharedPreferences `bank_detect_done`; reset by Purge All Data.
- Logo source: `praveenpuglia/indian-banks` (`assets/logos/<code>/{symbol,logo}.svg`), all 87 banks + hand-added `amex`.
- App version → `3.4.0+6`.

## Review Focus

1. Card with PIN but empty card number → list preview / hero must not show PIN digits (test in Task 1).
2. Restoring a pre-3.4 backup (no `bank_code`, no PIN field) → restores cleanly, `bankCode == null` (test in Task 5).
3. Card number with spaces/dashes, or shorter than 6 digits, fed to detection → normalised; <6 digits returns null, never throws (test in Task 6).
4. Turning "Store card PINs" off then on again with "Keep hidden" chosen → stored PINs reappear unchanged (test in Task 3).
5. Unknown/removed `bankCode` (e.g. backup from a future build) → renders today's no-logo look, no crash (test in Task 6).

---

## File Structure

| File | Responsibility |
|---|---|
| `lib/domain/card_fields.dart` (new) | `kPinFieldKey`, PIN predicates, primary-number pick, `fieldsExcludingPin` |
| `lib/core/services/share_text.dart` (new) | Pure builders for full / number-only / details text |
| `lib/core/services/pin_auth.dart` (new) | Fresh biometric check before PIN reveal/copy |
| `lib/core/banks/bank_registry.dart` (new) | Load `banks.json` + `bins.json`; `detect()`, `byCode()`, `all` |
| `lib/presentation/widgets/bank_logo.dart` (new) | SVG logo widget with null/unknown fallback |
| `lib/presentation/widgets/bank_picker.dart` (new) | Searchable bank picker bottom sheet |
| `lib/presentation/screens/settings/bank_detect_screen.dart` (new) | One-time "detect banks for existing cards" review |
| `assets/banks/**` (new) | SVGs, `banks.json`, `bins.json`, `SOURCE.md` |
| existing files | wired as each task lists |

---

### Task 1: PIN field helpers + leak-proof previews

**Files:**
- Create: `lib/domain/card_fields.dart`
- Modify: `lib/presentation/widgets/vault_widgets.dart` (`cardPreviewLine`, field count), `lib/presentation/screens/card_detail/card_detail_screen.dart` (`_HeroCard` primary pick), `lib/core/services/mini_vault_service.dart` (`launch`: fields + auto-copy)
- Test: `test/domain/card_fields_test.dart`, `test/presentation/card_preview_test.dart`

**Interfaces:**
- Produces:
  - `const String kPinFieldKey = 'PIN';`
  - `const Set<String> kPinCategories = {'creditCard','debitCard','prepaidCard'};`
  - `bool isPinField(DocumentField f)` — case-insensitive key match on `PIN`
  - `extension CardFieldsX on CardEntry { List<DocumentField> get fieldsExcludingPin; DocumentField? get primaryNumberField; bool get hasPin; }`
  - `primaryNumberField`: over `fieldsExcludingPin`, first sensitive field with ≥12 digits, else first sensitive field, else null (the existing mini-vault rule, now shared).

- [ ] **Step 1: Write failing tests**
  - `fieldsExcludingPin drops PIN regardless of case` — fields `[Card Number, pin, CVV]` → keys `[Card Number, CVV]`.
  - `primaryNumberField picks card number not PIN` — `[PIN 1234, Card Number 4111 1111 1111 1111]` → `Card Number`.
  - `primaryNumberField null when only PIN is sensitive`.
  - `cardPreviewLine never shows PIN` — card with `PIN=4321`, empty Card Number, `Cardholder Name=M J` → `'M J'`, and result does not contain `4321`.
  - Field-count fallback excludes PIN — card with only `PIN` → `'0 fields'`.

- [ ] **Step 2:** Run `flutter test test/domain/card_fields_test.dart test/presentation/card_preview_test.dart` → FAIL (missing file).
- [ ] **Step 3:** Implement `card_fields.dart`; switch `cardPreviewLine`, `_HeroCard`, and `MiniVaultService.launch` (both payload `fields` and auto-copy) to `fieldsExcludingPin` / `primaryNumberField`.
- [ ] **Step 4:** Run the tests → PASS; `flutter analyze` clean.
- [ ] **Step 5:** Commit `feat: PIN-safe field helpers for previews, hero and mini-vault`.

---

### Task 2: Send in parts

**Files:**
- Create: `lib/core/services/share_text.dart`
- Modify: `lib/presentation/screens/card_detail/card_detail_screen.dart` (share sheet ~L290–310, `_shareAsText` ~L384)
- Test: `test/core/share_text_test.dart`

**Interfaces:**
- Consumes: `CardFieldsX` (Task 1)
- Produces:
  - `String buildFullShareText(CardEntry card, String categoryLabel)` — byte-identical to today's `_shareAsText` output, but over `fieldsExcludingPin`.
  - `String? buildNumberOnlyText(CardEntry card)` — `primaryNumberField` value with all non-alphanumerics stripped; null if none.
  - `String buildDetailsText(CardEntry card)` — `card.label`, newline, then `Key: value` for every non-PIN field except the primary number field, no footer.

- [ ] **Step 1: Write failing tests**
  - `full text unchanged` — fixture card → exact expected string (`'Credit Card — HDFC Regalia\n' + '─'*32 + '\nCard Number: 4111 1111 1111 1111\n...\n\nShared from OfflinePocket'`), PIN absent.
  - `number only strips spaces and dashes` — `4111-1111 1111 1111` → `'4111111111111111'`.
  - `number only for ID uses ID number` — passport `A1234567` → `'A1234567'`.
  - `details excludes number and PIN, includes CVV` — contains `CVV: 123`, not `4111`, not `PIN`.
- [ ] **Step 2:** `flutter test test/core/share_text_test.dart` → FAIL.
- [ ] **Step 3:** Implement builders; make `_shareAsText` call `buildFullShareText`.
- [ ] **Step 4:** Add UI in `card_detail_screen.dart`:
  - New `ListTile` under "Share as text": title `Send in parts`, subtitle `Recommended — easy for the receiver to copy`, icon `Icons.call_split`.
  - Tap → same sensitive warning dialog as Share as text → choice dialog `Card number only` / `Card number, then details`.
  - Share #1 = `buildNumberOnlyText`; on `ShareResultStatus.success` log `ActivityType.sharedAsText`.
  - If "then details": after Share #1 returns (any status other than dismissed), show `AlertDialog('Send the rest?')` → Share #2 = `buildDetailsText`; log on success.
  - Hide the entry when `buildNumberOnlyText` returns null.
- [ ] **Step 5:** Tests PASS; manual check on device: WhatsApp receives two messages, first copies cleanly by long-press.
- [ ] **Step 6:** Commit `feat: add Send in parts share option`.

---

### Task 3: Store card PINs (setting, form, reveal)

**Files:**
- Create: `lib/core/services/pin_auth.dart`
- Modify: `lib/presentation/providers/settings_provider.dart`, `lib/presentation/screens/settings/settings_tab.dart`, `lib/presentation/screens/home/add_card_screen.dart`, `lib/presentation/screens/card_detail/card_detail_screen.dart`, `lib/domain/repositories/card_repository.dart`, `lib/data/repositories/card_repository_impl.dart`, `lib/presentation/providers/card_providers.dart`
- Test: `test/domain/card_fields_test.dart` (extend), `test/presentation/settings_provider_test.dart`

**Interfaces:**
- Consumes: `kPinFieldKey`, `kPinCategories`, `isPinField`, `hasPin` (Task 1)
- Produces:
  - `AppSettings.storePins` (bool, default false) + `SettingsNotifier.setStorePins(bool)`; prefs key `setting_store_pins`.
  - `List<DocumentField> visibleFields(CardEntry card, {required bool storePins})` in `card_fields.dart` — PIN hidden when `!storePins`.
  - `CardRepository.removeAllPins() -> Future<int>` — deletes PIN fields from every card, bumps `updatedAt`, returns count.
  - `class PinAuth { static Future<bool> confirm(); }` — `LocalAuthentication().authenticate(localizedReason: 'Confirm to view PIN', options: AuthenticationOptions(biometricOnly: false))`.

- [ ] **Step 1: Write failing tests**
  - `visibleFields hides PIN when storePins false, shows when true`.
  - `hide then show keeps PIN value` — same card through false→true yields original `PIN` value (Review Focus 4).
  - `storePins defaults false and persists` — `SharedPreferences.setMockInitialValues({})`, `setStorePins(true)`, new container reads `true`.
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3:** Implement setting + `visibleFields` + `removeAllPins`.
- [ ] **Step 4:** Settings tab: Security section `SwitchListTile('Store card PINs', subtitle: 'Keep each card\'s PIN in the vault. Never shared or shown in the floating window.')`. On switching off when any card `hasPin`: dialog `Delete {n} stored PINs` / `Keep them hidden` / Cancel.
- [ ] **Step 5:** Add/edit form: when `storePins` and category in `kPinCategories`, append a `PIN` row (masked, sensitive, regex above, numeric keypad, `readOnlyKey: true`) after CVV in `_populateDefaultFields` and in edit init if missing. When off, keep existing PIN rows out of the form but preserve them on save (merge back from `initialCard`).
- [ ] **Step 6:** Detail screen: render via `visibleFields`; PIN reveal and copy call `PinAuth.confirm()` first; "reveal all" does not reveal PIN.
- [ ] **Step 7:** Tests PASS; `flutter analyze` clean; manual: toggle, add PIN, reveal needs fingerprint, share/mini-vault lack PIN.
- [ ] **Step 8:** Commit `feat: optional encrypted card PIN behind Settings switch`.

---

### Task 4: `bankCode` column (DB v7) through entity and repository

**Files:**
- Modify: `lib/data/local/db/tables/card_entries_table.dart`, `lib/data/local/db/app_database.dart`, regenerate `*.g.dart`, `lib/domain/entities/card_entry.dart`, `lib/data/repositories/card_repository_impl.dart`
- Test: `test/data/migration_test.dart`

**Interfaces:**
- Produces: `CardEntry.bankCode` (`String?`, default null) + `CardEntry copyWith({String? bankCode, ...})` if not present (use a sentinel or `ValueGetter<String?>` to allow clearing); `CardRepository.setBankCode(String id, String? code) -> Future<void>`.

- [ ] **Step 1:** Failing test: open in-memory `AppDatabase(NativeDatabase.memory())`, insert card, `setBankCode('id','hdfc')`, `getById` → `bankCode == 'hdfc'`; `schemaVersion == 7`.
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3:** Add `TextColumn get bankCode => text().nullable()();`; `schemaVersion => 7`; `if (from < 7) await migrator.addColumn(cardEntriesTable, cardEntriesTable.bankCode);`; `dart run build_runner build --delete-conflicting-outputs`; map in save/update/_rowToEntry.
- [ ] **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat: store bank code per card (schema v7)`.

---

### Task 5: Backup carries `bank_code`; old backups still restore

**Files:**
- Modify: `lib/core/services/backup_service.dart` (export map ~L55, import ~L115)
- Test: `test/core/backup_compat_test.dart`

**Interfaces:**
- Consumes: `CardEntry.bankCode` (Task 4)

- [ ] **Step 1: Write failing tests**
  - `round trip keeps bank_code and PIN field` — export card with `bankCode: 'icic'` + PIN, import with same password → equal `bankCode`, PIN field present.
  - `pre-3.4 backup restores` — build payload JSON *without* `bank_code` and without PIN (same shape as v3.3 export), encrypt with the service's own path, import → `bankCode == null`, fields intact (Review Focus 2).
  - `file version unchanged` — first byte after magic equals the current `_fileVersion` value (assert against the literal constant used in 3.3.0).
- [ ] **Step 2:** Run → FAIL (bank_code missing).
- [ ] **Step 3:** Export `if (c.bankCode != null) 'bank_code': c.bankCode`; import `bankCode: m['bank_code'] as String?`.
- [ ] **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat: include bank code in backups (backward compatible)`.

---

### Task 6: Bank assets + `BankRegistry`

**Files:**
- Create: `assets/banks/<code>/symbol.svg`, `assets/banks/<code>/logo.svg` (87 from upstream + `amex`), `assets/banks/banks.json`, `assets/banks/bins.json`, `assets/banks/SOURCE.md`, `lib/core/banks/bank_registry.dart`, `lib/presentation/widgets/bank_logo.dart`
- Modify: `pubspec.yaml` (add `flutter_svg`, asset dirs), `lib/presentation/providers/app_providers.dart` (`bankRegistryProvider`)
- Test: `test/core/bank_registry_test.dart`, `test/presentation/bank_logo_test.dart`

**Interfaces:**
- Produces:
  - `class Bank { final String code; final String name; String get symbolAsset; String get logoAsset; }`
  - `class BankRegistry { BankRegistry(List<Bank> banks, Map<String,String> prefixes); static Future<BankRegistry> load(AssetBundle b); List<Bank> get all; Bank? byCode(String? code); Bank? detect(String cardNumber); }`
  - `detect`: strip non-digits; if <6 digits return null; longest-prefix match over `prefixes` keys (lengths 2–8).
  - `final bankRegistryProvider = FutureProvider<BankRegistry>(...)`
  - `BankLogo({required String? bankCode, double size = 28, bool full = false})` — `SizedBox.shrink()` when code null/unknown.
- Data:
  - Fetch upstream at a pinned commit via `gh api` / `git clone --depth 1`; copy `assets/logos/*/{symbol,logo}.svg` and reduce `data/banks.json` to `[{code,name}]`. Record repo URL + commit SHA + trademark note in `SOURCE.md`.
  - `amex`: hand-add symbol/logo SVG; `banks.json` entry `{"code":"amex","name":"American Express"}`.
  - `bins.json`: `{"34":"amex","37":"amex", ...}` curated 6-digit prefixes for: sbin, hdfc, icic, utib, kkbk, indb, yesb, idfb, ratn, fdrl, aubl, barb, punb, cnrb, ubin, bkid, ibkl, hsbc, citi, scbl, dbss (+ others found). Every value must exist in `banks.json` (enforced by test).

- [ ] **Step 1: Write failing tests**
  - `detects amex from 34/37` — `'3782 822463 10005'` → `amex`.
  - `longest prefix wins` — registry with `{'4':'x','411111':'y'}`, `'4111 1111 1111 1111'` → `y`.
  - `short or junk input returns null` — `''`, `'41'`, `'abcd'` → null (Review Focus 3).
  - `every bins.json value is a known bank` — load real assets via `rootBundle`, all `prefixes.values` in `all.map(code)`.
  - `every bank has both SVGs on disk` — iterate `all`, `File(symbolAsset).existsSync()`.
  - `BankLogo unknown code renders nothing` — `pumpWidget(BankLogo(bankCode: 'zzzz'))` finds no `SvgPicture` (Review Focus 5).
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3:** Add assets, `flutter_svg` (latest stable), registry, widget. Render-test every SVG once (`SvgPicture.asset` in a test loop); for any that fails, use that bank's upstream PNG and note it in `SOURCE.md`.
- [ ] **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat: bundle Indian bank + Amex logos with offline detection`.

---

### Task 7: Bank picker, add/edit confirmation, logos on cards

**Files:**
- Create: `lib/presentation/widgets/bank_picker.dart`
- Modify: `lib/presentation/screens/home/add_card_screen.dart`, `lib/presentation/widgets/vault_widgets.dart` (`VaultCardTile`, dashboard tile at ~L220), `lib/presentation/screens/home/vault_dashboard.dart` (favourites), `lib/presentation/screens/card_detail/card_detail_screen.dart` (`_HeroCard`), `lib/core/services/mini_vault_service.dart` + `lib/overlay/mini_vault_overlay.dart` (pass `bankCode`, show symbol in header)
- Test: `test/presentation/bank_picker_test.dart`

**Interfaces:**
- Consumes: `BankRegistry`, `BankLogo` (Task 6), `CardEntry.bankCode` (Task 4)
- Produces: `Future<String?> showBankPicker(BuildContext context, BankRegistry registry, {String? current})` — returns code, or `''` for "Other / none", or null if dismissed.

- [ ] **Step 1:** Failing widget test: picker lists all banks; typing `hdf` filters to HDFC; tapping returns `'hdfc'`.
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3:** Implement picker (search field + list rows `BankLogo` + name, "Other / none" last).
- [ ] **Step 4:** Add/edit (payment categories only): bank row under category showing current logo+name or `Choose bank`. On card-number field change (debounced) and after OCR fill, if `bankCode` unset and `detect` hits → inline banner `Looks like [logo] {name}` with `Correct` / `Change`. Save writes `bankCode`.
- [ ] **Step 5:** Show `BankLogo` on tile, favourites, hero (full logo), mini-vault header (symbol). Null → current layout unchanged.
- [ ] **Step 6:** Tests PASS; manual pass in light and dark themes.
- [ ] **Step 7:** Commit `feat: bank picker, detection prompt and logos on cards`.

---

### Task 8: One-time "Detect banks for my existing cards"

**Files:**
- Create: `lib/presentation/screens/settings/bank_detect_screen.dart`, `lib/presentation/providers/bank_detect_provider.dart`
- Modify: `lib/presentation/screens/settings/settings_tab.dart`, `lib/presentation/providers/card_providers.dart` (`purgeAll` clears flag)
- Test: `test/presentation/bank_detect_provider_test.dart`

**Interfaces:**
- Consumes: `BankRegistry.detect`, `CardRepository.setBankCode`, `kPinCategories`
- Produces:
  - `final bankDetectDoneProvider` (AsyncNotifier<bool>, prefs `bank_detect_done`) with `markDone()` and `reset()`.
  - `List<(CardEntry, Bank?)> detectionCandidates(List<CardEntry> cards, BankRegistry r)` — payment cards with null `bankCode`, paired with detection result.

- [ ] **Step 1: Write failing tests**
  - `candidates skip cards that already have bankCode and non-payment cards`.
  - `markDone persists; reset clears`.
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3:** Implement provider + `detectionCandidates`.
- [ ] **Step 4:** Settings entry `Detect banks for my existing cards`, visible only when `!done` and ≥1 candidate. Screen: matched rows (`[logo] name — ✓ / Change / Skip`), footer `{n} cards couldn't be matched — set them when editing`. `Save` writes confirmed picks then `markDone()`; back/cancel does not mark done.
- [ ] **Step 5:** `purgeAll` calls `reset()`.
- [ ] **Step 6:** Tests PASS; manual: run once, entry disappears, purge brings it back.
- [ ] **Step 7:** Commit `feat: one-time bank detection for existing cards`.

---

### Task 9: Release housekeeping

**Files:** `pubspec.yaml` (`version: 3.4.0+6`), `README.md` (Features: Card PIN, Bank logos, Send in parts; credit logo source + trademark note), `progress.md`, `PRIVACY_POLICY.md` (PIN stored encrypted, never shared)

- [ ] **Step 1:** Update docs; release note: "Restoring a 3.4 backup on an older app version shows PINs as a normal field."
- [ ] **Step 2:** `flutter analyze` and `flutter test` → all pass; `flutter build apk --release` succeeds.
- [ ] **Step 3:** Commit `feat: v3.4.0 — card PIN, bank logos, send in parts`.
