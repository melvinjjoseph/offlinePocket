# v3.4.0 — Card PIN, bank logos, send-in-parts sharing

Three user-requested features for OfflinePocket. Independent of each other;
build order: send-in-parts → PIN → bank logos.

## Why

- **PIN:** users want everything needed to use a card in one place.
- **Bank logos:** card labels are hard to read when picking a card; a real logo
  is recognisable at a glance. Coloured monogram badges were rejected — they
  look cheap and untrustworthy in a security app.
- **Send in parts:** when a card is shared as one multi-line message, the
  receiver can't cleanly copy the card number out of it.

## Goals / non-goals / anti-goals

Goals
- Optional, encrypted PIN on payment cards, gated by a Settings switch.
- Real bank logos on payment cards, auto-detected where possible, user-confirmed.
- An additional share option that sends the card number as its own message.

Non-goals
- Logos for non-payment categories (passport, licence, IDs).
- Worldwide bank coverage. Scope is major Indian banks + Amex.
- Any network lookup (BIN APIs, logo CDNs). The app stays offline-only.

Anti-goals (failure even if it "works")
- A PIN that leaks anywhere a CVV doesn't already go — share text, mini-vault,
  list previews, hero card, activity log.
- Breaking restore of existing `.opbackup` files.
- Replacing or changing the existing "Share as text" behaviour.

## Constraints

- Offline-only: all logos and detection data are bundled assets.
- Backup file version (`_fileVersion` in `backup_service.dart`) is checked with
  strict equality on restore — **must not be bumped**. New data is carried as
  optional JSON keys/fields, defaulting when absent (same pattern as
  `is_favorite` in v3.2.0).
- DB is at schema v6 (`app_database.dart`); new column needs a v7 migration.
- Android share sheet takes one payload per share → "parts" means sequential
  shares.

## Approaches (decided)

| Area | Chosen | Rejected | Why |
|---|---|---|---|
| Logo format | SVG via `flutter_svg` | Repo PNGs | Crisp at every size, small. One well-known offline package. |
| Bank storage | New nullable `bankCode` column on `card_entries` | Hidden field in `document_fields` | Clean, queryable; a hidden field would have to be filtered everywhere fields are listed. |
| PIN storage | Ordinary encrypted `DocumentField` named `PIN` | Separate encrypted column | Reuses encryption, masking, backup as-is; exclusions done by key. |
| Send in parts | Two sequential share sheets, prompt on return | — | Only workable shape on Android. |
| Logo source | Vendor `praveenpuglia/indian-banks` SVGs now; add Amex ourselves | Wait for licence | User's call: the repo has no licence; accepted the risk. |

## 1. Card PIN

**Setting:** Settings → Security → "Store card PINs", default **off**, persisted
in SharedPreferences alongside the other `AppSettings` (non-sensitive flag).

**Field:** key constant `kPinFieldKey = 'PIN'`, `FieldType.masked`,
`isSensitive: true`, regex `^[0-9]{4,6}$`. Only for `creditCard`, `debitCard`,
`prepaidCard`. Not added to `config.json` categories (that would force it on);
the add/edit form appends it to payment categories only while the setting is on.

**When setting is off:** PIN field hidden in add/edit and detail screens.
When the user switches it off and ≥1 card has a stored PIN, a dialog offers
**Delete N stored PINs** or **Keep them hidden**.

**Reveal / copy:** requires a fresh biometric/device-credential check
(`local_auth`) even when the vault is unlocked. Copy goes through
`ClipboardService.copySensitive` (auto-clear applies).

**Excluded everywhere else** — one shared helper, e.g.
`card.fieldsExcludingPin`, used by:
- "Share as text" and "Send in parts"
- Mini-vault payload and its auto-copy (`mini_vault_service.dart`)
- `cardPreviewLine` (`vault_widgets.dart`) — otherwise a card with no number
  would show "•••• 1234" = the whole PIN
- `_HeroCard` primary-field pick (`card_detail_screen.dart`) — same risk
- Field count text in previews

**Backup:** PIN travels as a normal field. Old backups have no PIN → nothing to
do. Known edge: restoring a *new* backup on a *pre-3.4* app shows the PIN as an
ordinary field. Accepted (owner-only scenario); note it in release notes.

## 2. Bank logos

**Assets:** copy `assets/logos/<code>/symbol.svg` and `logo.svg` for all 87
banks from `praveenpuglia/indian-banks` into `assets/banks/<code>/`, plus a
trimmed `banks.json` (code → display name). Add `amex` manually (code `amex`,
name "American Express"). Record source repo + commit hash in
`assets/banks/SOURCE.md` with the trademark note ("logos are property of their
respective banks; used for identification only").

**Detection data:** a bundled `assets/banks/bins.json`, hand-curated:
- prefix → bank code, longest-prefix match on the first 6 (or 8) digits.
- Amex: `34`, `37` → `amex`.
- Covers the ~30 banks users actually carry (SBI, HDFC, ICICI, Axis, Kotak,
  IndusInd, Yes, IDFC First, RBL, Federal, AU, BoB, PNB, Canara, Union, BoI,
  IDBI, HSBC, Citi, SCB, DBS, …). Incomplete by design — the picker is the
  fallback.

**Flow (add/edit payment card):**
1. On card-number entry/OCR, run detection.
2. Hit → show "Looks like **[logo] HDFC Bank** — Correct? / Change".
3. Miss or "Change" → searchable bank picker (logo + name grid/list), with
   "Other / none".
4. Saved to `bankCode`. Editable later from card edit.

**Display:** symbol (or full logo where wide enough) on `VaultCardTile`,
dashboard favourites, `_HeroCard`, and the mini-vault header. Fallback when
`bankCode` is null or unknown: today's look (no badge, no network logo).

**Storage:** `card_entries.bankCode TEXT NULL`, schema v6 → v7 migration (add
column, no backfill). Backups: optional `bank_code` key, null when absent.
Detection does **not** run retroactively on its own. Instead, a one-time
**"Detect banks for my existing cards"** action (Settings, and/or a dashboard
nudge when ≥1 payment card has no `bankCode`):
- Runs detection over every payment card with a null `bankCode`.
- Shows a review list of hits ("[logo] HDFC Bank — ✓ / change / skip") and a
  count of cards it couldn't match (those can be set on edit).
- Saves confirmed picks.
- Once the user has run it (completed, not just opened and cancelled), set a
  SharedPreferences flag `bank_detect_done = true` and never show the action
  again. Purge All Data resets the flag.

## 3. Send in parts

Existing **Share as text** is unchanged. Add a new entry beside it in the
share sheet: **"Send in parts"** with subtitle *"Recommended — easy for the
receiver to copy"*.

Flow:
1. Same sensitive-data warning dialog as Share as text.
2. Share #1: the bare number, digits only, no label, no spaces.
3. On return to the app, dialog "Send the rest?" (**Done** skips it) →
   Share #2: `<label>` + remaining non-PIN fields as `Key: value` lines
   (CVV included, as Share as text does today).
4. Each completed share logs its own `sharedAsText` activity event.

(Revised after device testing: an earlier "Card number only / then details"
choice dialog was removed as redundant — skipping the second message covers
"number only".)

The "primary number" is the same pick the mini-vault uses (first sensitive
field with ≥12 digits). Applies to any category; for IDs it sends the ID
number first.

## Left to the builder

- Exact layout of the bank picker and the "looks like…" confirmation.
- Whether to show symbol vs full logo per surface; sizing.
- Fixing any individual SVG that `flutter_svg` can't render (fall back to that
  bank's PNG if needed).
- Precise BIN prefixes for each bank (curate from public sources).
- Version bump to 3.4.0, README/progress.md updates.
