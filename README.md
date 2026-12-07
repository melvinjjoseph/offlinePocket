# OfflinePocket

A security-first, **offline-only** digital wallet for Android. Store cards and identity documents — credit/debit cards, passports, licences, national IDs — with on-device OCR scanning, AES-256-GCM encryption, and biometric access control.

**No cloud. No account. No network calls — ever.**

---

## Features

**Encrypted vault** — Cards and documents stored with field-level AES-256-GCM on top of a SQLCipher database. Keys are hardware-backed via the Android Keystore and never leave the device.

**Biometric lock** — Fingerprint/face unlock on launch and on return to foreground, with device PIN as fallback. Auto-locks after a configurable idle timeout.

**Card scanning** — Two-step front/back capture with on-device OCR (Google ML Kit). Fields are auto-filled; scanned images are encrypted at rest and never touch the gallery.

**Smart fields** — Per-category validation, masked sensitive values with tap-to-reveal, month/year picker for card expiry, and numeric keypads where appropriate.

**Clipboard protection** — Copied sensitive values auto-clear after a configurable timeout, with a retry on app resume to defeat Android's background-write restrictions.

**Favorites** — Pin the cards you reach for most; they lead the dashboard. When nothing is pinned, the row falls back to your recently-opened cards. Favorite state is stored in the vault and travels with your backups.

**Backup health** — Because there is no cloud copy, the app tracks which cards have changed since your last backup and marks them discreetly (a dashboard nudge, a per-card dot, and a status line in Settings) so an export never silently falls behind.

**Activity log** — A local audit trail of every action that moves data out of the app — shares and backup exports — plus unlocks, failed unlocks, and purges. Records references only, never values.

**Encrypted backup & restore** — Export an `.opbackup` file protected by AES-256-GCM with a PBKDF2-SHA256 derived key (100k iterations). Share it anywhere; restore by simply opening the file. Cards already on the device are skipped.

**Screen protection** — `FLAG_SECURE` blocks screenshots and hides the app in the task switcher.

**Purge All Data** — Irreversible wipe of every card, image, and the encryption key, behind a type-to-confirm dialog.

**Themes** — Dark, light, or follow system.

**Guided tour** — A six-slide walkthrough of the security model on first launch, replayable any time from **Settings → How OfflinePocket Works**.

**Floating mini-vault** — Float a card's fields in a draggable, screenshot-blocked window over other apps for one-tap copying without app-switching (Android). Runs in an isolated engine that never touches the database, auto-copies the card number on launch, and closes on return to the app or on any vault lock. Requires the "Display over other apps" permission, granted on first use.

**Card PIN (optional)** — Turn on **Settings → Store Card PINs** to keep a PIN with each credit, debit or prepaid card. It's encrypted like every other field, fully masked, and revealing or copying it asks for your fingerprint or face again. It is never included when sharing, never shown in the floating window, and never appears in card previews. Switching the setting off lets you delete stored PINs or keep them hidden.

**Bank logos** — Cards show their bank's logo so you can pick the right one at a glance. The bank is detected offline from the first digits of the card number and confirmed by you ("Looks like HDFC Bank — Correct?"), or chosen from a searchable list. Covers 87 Indian and India-operating banks plus American Express. A one-time **Detect banks for my existing cards** action in Settings adds logos to cards saved before this feature.

**Send in parts** — Alongside *Share as text*, a recommended option that sends the card number as its own message (digits only), then optionally the remaining details as a second message — so the receiver can long-press-copy the number cleanly.

### Supported categories

Credit Card · Debit Card · Prepaid Card · Passport · Driving Licence · National ID · Generic ID

---

## Security Architecture

| Layer | Mechanism |
|---|---|
| Access control | Android Biometric API (`local_auth`), PIN/pattern fallback |
| Encryption | AES-256-GCM (authenticated) |
| Key storage | Android Keystore via `flutter_secure_storage` |
| Database | SQLCipher + field-level AES-256-GCM |
| Images | App-private storage, AES-256-GCM encrypted |
| Backups | AES-256-GCM + PBKDF2-SHA256 (100k iterations, 16-byte salt) |
| OCR | On-device (ML Kit) |
| Network | **None** |

No plaintext values are written to disk. Backup files are opaque without the password.

> **Note:** Data shared via the system share sheet leaves OfflinePocket's encryption model. The Activity log exists so those moments stay visible.

---

## Tech Stack

Flutter 3.44 · Riverpod · Drift/SQLite · SQLCipher · PointyCastle · ML Kit · go_router · flutter_svg

---

## Third-party data

- Bank logos: [praveenpuglia/indian-banks](https://github.com/praveenpuglia/indian-banks). Logos are trademarks of their respective banks, used only to help users identify their own cards; OfflinePocket is not affiliated with any bank.
- Card-number prefixes: [Techbuddie-Solutions/binlist-data](https://github.com/Techbuddie-Solutions/binlist-data) (a merge of [iannuttall/binlist-data](https://github.com/iannuttall/binlist-data) and [venelinkochev/bin-list-data](https://github.com/venelinkochev/bin-list-data)), licensed CC-BY-4.0.
- American Express mark: [Simple Icons](https://github.com/simple-icons/simple-icons), CC0.

Details in `assets/banks/SOURCE.md`; regenerate with `tool/build_bank_assets.py`.

---

## Project Structure

```
lib/
  core/          config, crypto, keystore, OCR, services
  data/          Drift database, DAOs, repositories
  domain/        entities, repository interfaces, use cases
  presentation/
    providers/   Riverpod state
    screens/     auth, home (shell + dashboard), card_detail,
                 scanner, activity, settings, backup, onboarding
    theme/       app_theme.dart — palette, type, NeonTheme extension
    widgets/     shared UI
```

---

## Building

```bash
flutter pub get
flutter build apk --release
```

> Use `flutter run --release` to update an existing install. `flutter install` uninstalls first, wiping stored data.

Releases are built automatically by GitHub Actions on any `v*` tag.

---

## Releases

Pre-built APKs are on the [Releases](https://github.com/melvinjjoseph/offlinePocket/releases) page, signed with a stable release keystore (v2.0.0+).

To sideload: download the `.apk`, enable **Install unknown apps** for your browser/file manager, then open it.

---

## Privacy

OfflinePocket collects nothing. See [PRIVACY_POLICY.md](PRIVACY_POLICY.md).

---

## Roadmap

- [x] Search
- [x] Encrypted backup & restore
- [x] Activity log
- [x] Favorites & backup-health tracking
- [x] Floating mini-vault overlay (Android)
- [x] Card PINs, bank logos, send in parts
- [ ] iOS support
