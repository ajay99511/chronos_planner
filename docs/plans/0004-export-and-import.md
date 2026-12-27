# Plan: Export all your data to a file, and import it back

**Tier:** Consequential. It creates a file format that becomes a public
contract, and an import that writes to every user table.
**Author / date:** Claude Code with the product owner, 2026-12-26.
**Status:** Proposed. Not started; waiting for the owner's approval and the
open questions in §6.

## 1. Problem and outcome

Today a user's data survives a phone change only through Android's own
backup (ADR 0024), which needs a Google account, a screen lock and the same
or a newer Chronos. It does not help on Windows, between Android and
Windows, or when the user wants a copy they hold themselves.

**Outcome.** Profile → *Your data* → **Export** writes one file, anywhere
the user picks. **Import** reads such a file and adds what is in it without
removing or duplicating anything, and then says what it did ("Added 12
tasks and 4 receipts; 31 were already here").

**Not in scope:** automatic or scheduled exports (a later slice if wanted),
cloud sync, sharing between users, importing other apps' files.

## 2. What is exported

Every user table, at the current schema (v19):

| Table | Key that identifies a row on any device |
|---|---|
| `day_plans`, `tasks` | Their text ids (UUIDs, made on the device that created them) |
| `plan_templates`, `template_tasks`, `template_active_days` | Template id; (template id, day) |
| `todo_items` | Id |
| `purchases` | Id |
| `store_policies` | (store key, seller key) |
| `suggestion_dismissals` | (store key, field, value) |
| `preferences` | Key |

Not exported:
- **`receipt_findings`**: anonymous statistics about imports, which mean
  nothing on another phone and are capped at 500 (ADR 0023).
- **Ring songs** (`sounds/`): binary, up to 20 MB each. A to-do's song
  path is kept; on a device without that file the alarm uses the default
  sound, as it already does (ADR 0024). See open question 2.
- **The diagnostics log**, and anything the alarm plugins hold (re-armed
  from the data after import).

Every row is keyed by a value made on the device, not by a local
auto-increment id, so rows match across devices without guessing.

## 3. The file

- JSON, UTF-8, named `chronos-export-YYYY-MM-DD.json`.
- Top level: `{"format": "chronos-export", "formatVersion": 1,
  "schemaVersion": 19, "exportedAt": "<UTC ISO-8601>", "app": "1.x.y",
  "tables": {"<table>": [<row>, …]}}`.
- Rows use the column names of the Drift data classes' `toJson`; dates
  are ISO-8601 in UTC.
- **`formatVersion` is a contract.** Version 1 is readable by every later
  Chronos. A newer `formatVersion` than the app knows is refused with "This
  file is from a newer Chronos; update the app first."
- An older `schemaVersion` is upgraded on import by the same rules the
  migrations use (each later column has a default); a newer one is refused.

## 4. Import rules (the invariants)

1. **One transaction.** Either every row is applied or none is; a failure
   midway leaves the database exactly as it was.
2. **Merge only.** Import never deletes and never overwrites a row the
   device already has (same key). It adds what is missing. A row with the
   same key and different content is counted as "already here" and left
   alone (open question 1).
3. **Safe to repeat.** Importing the same file twice changes nothing the
   second time.
4. **Untrusted input.** At most 20 MB; strict JSON decoding; every row
   checked against the same validation the app's own writes use (the
   `CHECK` constraints, ADR 0004) before the transaction starts; foreign
   keys must resolve inside the file or the database. A file that fails is
   refused whole, with the first reason in plain words.
5. **Counts, not "Done".** The result says what was added and what was
   already there, per kind.
6. **No permissions, no network.** The system file dialogs only
   (`file_picker` on Android uses the Storage Access Framework).
7. After an import, notifications are re-armed from the database, as at
   startup.

## 5. Slices

| # | Slice | Proof |
|---|---|---|
| S1 | `lib/features/settings/data/export_format.dart` (or a new `backup` feature): pure codec, file ⇄ typed rows, format/schema checks | Unit tests: round trip; newer format refused; truncated and oversize files refused |
| S2 | Export: read every table in one read transaction, encode, write via the save dialog | Test on an in-memory database: export then decode equals the rows |
| S3 | Import: validate, then merge in one transaction; result counts | In-memory database tests: **import twice changes nothing**; **a failure mid-transaction leaves the database unchanged**; a different-content row is kept; foreign keys resolve |
| S4 | Profile → *Your data* section: Export, Import, the result message, errors | Widget tests, the accessibility screen list, screenshots at 320 px and ×2 text |
| S5 | Docs: ADR 0025 (the format as a contract), CHANGELOG, SECURITY.md (an exported file is unencrypted and the user's to keep safe), features.yaml | CI |
| S6 | Device: export on the emulator, import on a fresh install and on Windows; `tool/device_data_check.dart` counts match | Recorded in the PR |

## 6. Open questions for the owner

1. **Same key, different content** (the item was edited on one device
   after the export): keep the device's version (recommended: import
   never changes what you have), or take the newer one by an
   `updatedAt` that the tables do not all have yet?
2. **Ring songs:** leave them out (recommended: the file stays small and
   text), or offer a second "with songs" export as a zip?
3. **Where in the app:** Profile → *Your data* (recommended), or also a
   prompt after a fresh install with no data?
4. **Windows:** include in S6 (recommended, since the format is the same),
   or Android only first?

## 7. Risks

- The format outlives the schema: every later migration must also say how
  a v1 file's rows map, and a test must import a v1 fixture forever.
- An export is an unencrypted copy of everything, outside the app's
  private storage. The export dialog says so in one line.
- Fixtures must be invented data only (AGENTS.md: no real receipts, names
  or addresses).
