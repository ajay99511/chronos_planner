# Plan: Know each store's policy, show what a receipt did and did not say, and learn from it on the device

**Tier:** Consequential. It adds schema migrations (v17–v19), a new kind of
stored data about user behaviour, a new tab, and a seam for a future cloud
service.
**Author / date:** Claude Code with the product owner, 2026-12-24.
**Status:** Done (2026-12-24): S1–S7. Remaining device checks are listed under Verification.

## 1. Problem and outcome

**Outcome.** When someone reads a receipt, they see, field by field, what the
receipt actually said and what the app filled in or could not find. Every
deadline comes from the best source available: a date printed on the
receipt, then a policy the user confirmed for that store or seller, then a
typical value. Over time the app gets each store right with no extra typing.
The app also records the gaps it sees (never the purchases themselves), so a
later release can improve the defaults for everyone.

**Users / actors.**
- The person adding receipts: Amazon order pages (photo, PDF), Walmart and
  Target slips and photos, and emails.
- The product owner, who will later use the recorded gaps across users to
  improve presets. That happens in a future release, with consent.

**Domain context** (bounded context: Receipts, `lib/features/purchases/`).
- **Purchase:** one item. It has a start date, a return window and a
  warranty, and its deadlines are always derived from those, never stored
  (`purchase_model.dart:191`).
- **Store policy (new):** what one store, or one seller at a store, usually
  allows: a return window, a warranty, and where each value came from.
- **Finding (new):** one anonymous record per confirmed import. It says which
  fields the receipt had, which were missing, which the user corrected, and
  any printed policy values.
- **Analyser (new):** turns a parsed receipt plus the known policies into
  suggestions, each with its source.

**Invariants.**
1. Every deadline is derived from `startDate` plus a length. Changing a
   receipt's date moves all of its deadlines. That is what ReceiptSheet
   promises today.
2. A printed date beats a confirmed policy, and a confirmed policy beats a
   typical value. A typical value is always labelled "typical — check".
3. **A store policy never changes without the user saying yes.**
4. **A finding contains no item names, prices, order numbers, addresses,
   card digits or free text.** It holds only counts, field-presence flags,
   store or seller names and policy numbers.
5. **Nothing leaves the device.** Cloud analysis and finding export do not
   exist in this plan; the cloud flag is compile-time and off.
6. Existing purchases keep exactly the same deadlines after the migration.

**Acceptance criteria.**
- [ ] A warranty can be entered as days, months or years. "90 days" ends
      exactly 90 days after the start, "2 years" ends exactly 2 years after it.
      Existing `warranty_months` rows keep identical `warrantyEndsOn` dates
      (migration test).
- [ ] A return window can be entered in days, weeks or months. It is stored
      as days; months are counted on the calendar from the start date (Dec 1
      plus 1 month is 31 days), and the field's hint shows the resulting date.
- [ ] A receipt that prints a warranty ("1 Year Limited Warranty", "Warranty:
      90 days", "2 yr protection plan") pre-fills that item's warranty, and
      the review screen labels it "Printed on receipt".
- [ ] A receipt-level return statement ("90 day return policy", "Return
      by 03/24/2027", "Returns within 30 days") pre-fills the window and is
      labelled "Printed".
- [ ] "Sold by: X" is kept as the item's seller. On Amazon, a seller's
      confirmed policy applies before Amazon's.
- [ ] For every item, the review screen shows where its return window and
      warranty came from: *Printed*, *Your policy for Amazon*, *Typical for
      Amazon — check*, or *Not on the receipt*. Each label is text, not
      colour alone.
- [ ] When the user sets a window or warranty that differs from the known
      policy, the review screen offers an unticked box: "Use 45 days for
      Costco from now on". The policy changes only if the box is ticked.
- [ ] Amazon's holiday extension (bought Nov 1 – Dec 31, returnable until
      Jan 31) is labelled "Holiday return window", and it never becomes a
      policy suggestion.
- [ ] A new **Stores** view inside the Receipts tab lists each store and
      seller with receipts, plus the typical stores. Each shows its return
      window and warranty with their sources, and "Receipts from here
      usually don't include: warranty, price" once there are at least 3
      findings. Each policy can be edited or reset to typical.
- [ ] When the findings show the same correction twice for one store (e.g.
      the window set to 30 on two Walmart receipts), the Stores view offers
      "Use 30 days for Walmart?" with Accept and Dismiss buttons. Dismissing
      stops that suggestion from coming back.
- [ ] The findings table never holds more than 500 rows; the oldest are
      deleted first. A test asserts the columns contain none of the excluded
      data in invariant 4.
- [ ] `ReceiptAnalyzer` has one implementation, `OnDeviceReceiptAnalyzer`.
      `FeatureFlags.cloudReceiptAnalysis` is `false` and no code path reads
      the network.
- [ ] The tax-line bug is fixed (done in `ea11941`), and every Amazon order
      fixture still parses.

**Non-goals.**
- Sending findings anywhere, or any cloud or LLM analysis. This needs
  consent UI, a backend and a privacy policy, and the owner said no cloud
  yet. The seam is built; nothing behind it is.
- Category rules (e.g. "Walmart electronics 30 days"). They need product
  categories the receipts don't reliably give. The existing caveat text
  stays.
- Learning without asking. The owner chose ask-before-saving.
- Non-US date formats and currencies. ADR 0007 makes the app US-only for now.

**Constraints.** Android first. Policies stay on the device (ADR 0016). Drift
migrations are tested along the whole chain
(`test/persistence/local/migration_chain_test.dart`). AGENTS.md requires
updating the feature map, an ADR and a CHANGELOG entry.

**Assumptions.**
- **A1 (load-bearing):** printed warranty phrases are rare on order pages
  but common on electronics slips. This is checked against the fixtures in
  S2. If it's wrong, warranties stay mostly "Not on the receipt", which is
  honest.
- **A2:** "Sold by" names are stable enough to key a policy on. They are
  case- and space-normalised, and an edit can merge duplicates later.
- **A3:** no released installs exist (`CHANGELOG.md` says so), so the
  migrations only need to keep the owner's and testers' data correct.

## 2. Current state

- **Parser:** `receipts/receipt_parser.dart` (one engine) and
  `receipts/retailer_templates.dart` (one template per retailer, as data).
  `ParsedReceiptItem` has a name, quantity, price, start date, `returnBy`
  and `awaitingDelivery`. "Sold by" is recognised as a detail line, then
  discarded.
- **Review screen:** `ui/receipt_review_screen.dart` has one window and one
  warranty for the whole receipt (from `StorePreset`), plus each item's
  printed `returnBy` turned into a window via `printedWindowDays`
  (`receipt_import.dart`).
- **Presets:** `data/store_presets.dart` holds eight typical US windows,
  `const`, with no warranty.
- **Purchase:** `data/purchase_model.dart` stores `returnWindowDays` and
  `warrantyMonths`. `warrantyEndsOn = startDate.addMonths(months)`. Rules are
  in `validatePurchaseFieldsAt`, and the SQL CHECKs mirror them
  (`persistence/local/tables.dart:316`, ADR 0004).
- **Schema** is v16 (`app_database.dart:127`). The migration pattern is the
  `if (from < N)` blocks in `onUpgrade`, tested by `migration_test.dart` and
  `migration_chain_test.dart`.
- **Feature flags:** none exist yet.

**Patterns to follow.** Repository plus provider:
`local_purchase_repository.dart` and `state/purchase_provider.dart`. Data
lives in `data/`, pure logic in `receipts/`, and widgets in `ui/`.

**Must not break:**
- Reminders (`services/purchase_reminders.dart`) and calendar deadlines
  (`purchase_schedule_deadlines.dart`). Both read `warrantyEndsOn`.
- Demo purchases (`demo_purchases.dart`, ADR 0014).
- The deadline ring (`purchase_cards.dart:114`).
- Duplicate detection on import (`isAlreadyTracked`).

## 3. Design

**Approach.** The warranty becomes a length plus a unit. The parser learns to
read warranty and return statements and the seller. A pure
`OnDeviceReceiptAnalyzer` combines the parse with the stored policies into
suggestions, each with its source. The review screen shows those sources and
the "use from now on" box. Policies and findings get their own tables. A
Stores view reads both.

**Contracts.**

```dart
// data/purchase_model.dart
enum DurationUnit { day, week, month, year }  // week: return windows only
@immutable class PolicyLength { final int amount; final DurationUnit unit;
  CalendarDate after(CalendarDate start); }   // day/week addDays, month/year addMonths
// Purchase: replace `int? warrantyMonths` with `PolicyLength? warranty`.
// warrantyEndsOn => warranty?.after(startDate)
// Limits: 1–7305 days, 1–240 months, 1–20 years. Return window stays int days.

// receipts/receipt_parser.dart
class ParsedReceiptItem { ...; final String? seller; final PolicyLength? warranty; }
class ParsedReceipt { ...; final int? returnWindowDays;          // "90 day return"
                            final CalendarDate? returnBy;          // receipt-level
                            final PolicyLength? warranty; }        // receipt-level

// receipts/receipt_analyzer.dart
enum ValueSource { printed, holidayPrinted, yourPolicy, typical, none }
@immutable class Suggested<T> { final T? value; final ValueSource source; }
@immutable class ItemAnalysis { final Suggested<int> returnWindowDays;
  final Suggested<PolicyLength> warranty; final List<ReceiptGap> gaps; }
enum ReceiptGap { noDate, noStore, noOrderNumber, noPrice, noReturnInfo, noWarranty }
abstract interface class ReceiptAnalyzer {
  ReceiptAnalysis analyze(ParsedReceipt r, PolicyBook policies, {required CalendarDate today}); }
class OnDeviceReceiptAnalyzer implements ReceiptAnalyzer { ... }  // pure, sync

// core/feature_flags.dart
abstract final class FeatureFlags {
  static const bool cloudReceiptAnalysis =
      bool.fromEnvironment('CLOUD_RECEIPT_ANALYSIS');  // false; nothing reads it but a test
}

// data/store_policy.dart
@immutable class StorePolicy { final String store; final String seller; // '' = whole store
  final int? returnWindowDays; final PolicyLength? warranty; final DateTime updatedAt; }
class PolicyBook { StorePolicy? confirmed(String store, String seller);
  StorePreset? typical(String store); }   // seller policy, then store policy, then preset
```

**Schema** (each part is its own version, with `if (from < N)` and a
migration test):
- **v17:** `purchases`:
  - add `warranty_amount INT NULL` and `warranty_unit TEXT NULL CHECK
    (warranty_unit IN ('day','month','year'))`, plus a paired CHECK: both
    null or both set, amount within the unit's range;
  - backfill `amount = warranty_months, unit = 'month'`;
  - add `seller TEXT NOT NULL DEFAULT '' CHECK (length(seller) <= 100)`;
  - drop `warranty_months`. Rebuild with drift's `TableMigration`, as the
    v15 change did. Copy that pattern and check its quarantine (ADR 0005).
- **v18:** `store_policies(store TEXT, seller TEXT DEFAULT '',
  return_window_days INT NULL, warranty_amount INT NULL, warranty_unit TEXT
  NULL, updated_at, PRIMARY KEY(store, seller))`. Stores are keyed by their
  normalised lower-case name; the display name is a separate column. The
  same CHECKs apply as on `purchases`.
- **v19:** `receipt_findings(id INTEGER PK, observed_at, store TEXT, seller_count INT,
  source TEXT CHECK IN ('photo','pdf','paste'), items INT, items_with_price INT,
  items_with_return_by INT, items_with_warranty INT, has_date BOOL, has_order_number BOOL,
  printed_window_days INT NULL, printed_warranty_months INT NULL, holiday BOOL,
  corrected_window_to INT NULL, corrected_warranty_months INT NULL, parser_version INT)`.
  This has no text column except `store`, a policy key, and no item-level
  rows. Keep at most 500 rows, deleting the oldest on insert.
  `suggestion_dismissals(store, seller, field, value)` goes in the same
  version.

**Flow (import).**
1. Capture.
2. `parseReceipt`.
3. `OnDeviceReceiptAnalyzer.analyze(parsed, policyBook)`.
4. The review screen shows each item with its sources and gaps.
5. The user confirms.
6. In one transaction:
   - insert the purchases;
   - upsert the store policy if the box was ticked;
   - insert the finding.
   If the finding insert fails, log it and still save the purchases. A
   finding is never worth losing a purchase. If the policy upsert fails, roll
   back the whole transaction and show an error, because the user asked for
   it.

**Cross-cutting.**
- **Privacy:** invariants 4 and 5. ADR 0023 lists every finding column and
  why it is needed. No export, and no flag reads it.
- **Validation:** `PolicyLength` limits sit in `validatePurchaseFieldsAt`
  and are mirrored in SQL. Parsed values pass through `fit*` clamps, as
  today.
- **Observability:** a logger line per import with counts only. The
  findings table is the record.
- **Performance:** the analyser is pure and synchronous, and handles tens of
  items. The policy book loads once per review screen. N/A beyond that.
- **Accessibility:** each source label is text, never colour alone. The
  "use from now on" box is a CheckboxListTile, so it is labelled. The Stores
  view goes through the `responsive_layout_test` matrix and the a11y suite.
- **Authz:** N/A. Single-user, local.

## 4. Design judgment

**Must be right now:**
- How the warranty is stored (a one-way door once released).
- What a finding row contains. Privacy can't be retrofitted onto data
  already collected.
- The order of precedence for values.

**At ship:** source labels, the "use from now on" box, the Stores view, the
500-row cap, and the dismissal memory.

**Deferred, with a seam:**
- Cloud analysis: the `ReceiptAnalyzer` interface plus a compile-time flag.
- Finding export and cross-user pooling: the findings table and a future
  `FindingsExporter` that needs consent. It is not written now.
- Category rules: `StorePreset.caveat` stays.

**Explicitly not doing:** auto-learning, item-level findings, storing
receipt text.

| Tempting generalisation | Evidence | Decision |
|---|---|---|
| `ReceiptAnalyzer` interface | The owner named a second (cloud) implementation | Interface with one implementation. The cloud one is **not** stubbed |
| Remote-config flag service | No backend exists | One compile-time `const`; replace when a backend exists |
| Units on the return window in storage | Receipts state returns in days; months only as input | Keep `int` days; convert at input |
| Generic "observations" event log | One use case: receipt gaps | A typed `receipt_findings` table, not a JSON blob |

**Decision: store the warranty as a length and unit, not an end date (Q1).**
- **Context:** the owner chose "end date" so that every unit is exact.
  However, deadlines are derived by design. ReceiptSheet moves every
  deadline when the date changes, and an end date would silently stop doing
  that.
- **Alternatives:**
  - An end date is exact, but breaks invariant 1.
  - Months only is approximate for "90 days".
  - Days only can't say "2 years" exactly across leap years.
- **Consequences:** exact in every unit, and deadlines still move with the
  date. One extra column. Reversible before release.

## 5. Risks and failure modes

| Risk | L | I | Mitigation / signal |
|---|---|---|---|
| v17 rebuild loses or changes warranties | L | H | The migration test asserts `warrantyEndsOn` is identical for every row; quarantine per ADR 0005 |
| Warranty phrases misread from marketing text ("lifetime warranty on Prime") | M | M | Only within an item block or at the receipt foot; labelled "Printed", always editable; fixtures |
| Seller names fragment policies ("CBAZY" vs "Cbazy Store") | M | L | Normalise; the user edits or resets in Stores |
| A finding leaks personal data through `store` (a person's name as a seller) | L | M | Store is a policy key the user sees in Stores; it is not exported; ADR documents it |
| Holiday dates become a policy | M | M | `holidayPrinted` source is excluded from suggestions (test) |

**Worst realistic failure:** a wrong policy is applied silently to many
items. It is prevented by invariant 3 and by every typical or policy value
being labelled on the review screen.

## 6. Slices

### S1 — Warranty in any unit (v17) and units in the forms
- **Changes:**
  - `purchase_model.dart`: `PolicyLength`, the `warranty` field, limits,
    `warrantyEndsOn`;
  - `tables.dart` and `app_database.dart`: v17, including `seller`;
  - repository mapping;
  - `purchase_sheet.dart` and `receipt_review_screen.dart`: number plus a
    unit dropdown (warranty: day/month/year; return: day/week/month);
  - the hint shows the resulting date;
  - `demo_purchases.dart`;
  - the reminder and deadline services (getter only);
  - `build_runner`.
- **Acceptance:** "90 days" ends exactly 90 days after the start, and "2
  years" exactly 2 years after it. Migrated rows keep identical end dates.
  The return window in months is stored as calendar-exact days.
- **Verify:**
  - `flutter test test/persistence test/features/purchases`;
  - the migration chain test from v16 with warranty rows;
  - screenshots at 320×568 with 1.5× text.
- **Rollback:** revert. There are no released installs (A3).
- **Risk retired:** the one-way-door schema change.

### S2 — The parser reads warranty, return statements and the seller
- **Changes:**
  - `receipt_parser.dart`: item-block and footer warranty phrases,
    receipt-level window and return-by, `seller` from "Sold by" (it stops
    being discarded);
  - `retailer_templates.dart`: per-retailer phrases where they differ, e.g.
    Walmart's "RETURN BY", Target's "Return by";
  - fixtures: redacted Walmart and Target slips with policy footers, and an
    electronics slip with a warranty.
- **Acceptance:** the criteria above for warranty, statements and seller.
  Every existing fixture is unchanged.
- **Verify:** `flutter test test/features/purchases/receipts`.

### S3 — Analyser, flag and sources on the review screen (no persistence yet)
- **Changes:**
  - `receipts/receipt_analyzer.dart`;
  - `core/feature_flags.dart`;
  - `receipt_review_screen.dart` shows a source label per item and receipt
    gaps ("Not on the receipt: warranty, price");
  - holiday detection.
- **Policy book:** presets only.
- **Acceptance:** every item shows a source. A holiday return is labelled.
  The flag is false and asserted by a test.
- **Verify:** analyser unit tests; a review-screen widget test; screenshots.

### S4 — Store policies (v18), with ask-before-saving
- **Changes:**
  - `data/store_policy.dart`, a repository and the provider;
  - `PolicyBook` precedence;
  - the review screen's "Use X for Store from now on" box (unticked);
  - the item sheet's preset chips read the policy book (a confirmed policy
    shows as "Your Costco: 45 days");
  - the transactional save.
- **Acceptance:** a policy changes only when the box is ticked. A seller
  policy beats the store's. A printed date beats both.
- **Verify:** repository tests and widget tests.

### S5 — Findings (v19), anonymised and capped
- **Changes:**
  - `data/receipt_findings.dart` and the repository;
  - recorded at confirm;
  - the 500-row cap;
  - the correction counts used for suggestions, and dismissals.
- **Acceptance:**
  - the row matches the import;
  - a schema test asserts the column list exactly, so adding a column fails
    until ADR 0023 is updated;
  - the oldest row is deleted at 501;
  - a failed finding insert still saves the purchases.
- **Verify:** repository and flow tests.

### S6 — The Stores view in the Receipts tab
- **Changes:**
  - `ui/store_policies_view.dart`;
  - an "Items | Stores" segmented control under the Receipts title;
  - a policy edit sheet (with DiscardGuard);
  - suggestion cards with Accept and Dismiss;
  - "usually don't include" lines from findings (at least 3).
- **Acceptance:** the Stores criteria above. The state matrix: no receipts,
  presets only, a seller under Amazon, a suggestion, edited and reset.
- **Verify:** widget tests; the responsive matrix; the a11y suite; the
  UX-quality screenshot pass.

### S7 — Remaining review polish
- #9: the Add button gets a text label once the list has items.
- #10: a progress indicator in Save.
- #8: the sheet header shrinks while the keyboard is open.
- #11: an ADR note that `$` and the presets are US-only (ADR 0007
  amendment).

## 7. Verification

- **Unit tests:** `PolicyLength`, the parser (fixtures), the analyser
  (precedence, holiday, gaps), `PolicyBook`, and the finding builder (no
  excluded data).
- **Migration tests:** v16→v17→v18→v19 along the chain, with seeded rows.
- **Widget tests:** the review screen sources and box, the sheet units, the
  Stores view states.
- **Every slice:** `flutter analyze --fatal-infos --fatal-warnings`,
  `dart run tool/feature_map.dart check`, `flutter test`, and
  `build_runner` when tables change.
- **Device:** import the owner's Amazon PDF and a Walmart photo on the
  emulator or a phone. Confirm the sources, a policy save and the Stores
  view.

**Rollout:** commits on `feat/neon-glass-redesign`, one per slice.
- ADR 0023 (store policies and findings: privacy, precedence, flag).
- Amendments to ADR 0015 (warranty units) and ADR 0016 (analyser seam,
  seller).
- CHANGELOG entries per slice.
- Feature map: new files are under the purchases glob; `core/feature_flags`
  needs an owner entry.

**Stop-and-ask triggers:**
- Any finding column beyond the ones listed above.
- Any code that reads `FeatureFlags.cloudReceiptAnalysis` outside a test.
- The v17 rebuild needing to quarantine rows.
- A parser change that alters an existing fixture's output.

## 8. Open questions (resolved 2026-12-24)

| # | Question | Answer |
|---|---|---|
| Q1 | Store the warranty as an end date, or as length + unit? | **Length + unit.** Deadlines stay derived (invariant 1) |
| Q2 | Should Stores list typical-only stores? | **Yes, collapsed** under "Other stores" |
| Q3 | Findings retention? | **The last 500 imports**, with no age limit |
