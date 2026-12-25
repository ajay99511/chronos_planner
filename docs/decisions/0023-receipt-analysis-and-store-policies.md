# 0023 — Receipts are analysed on the device, with every suggestion's source shown

**Status:** Accepted (2026-12-24). Plan 0003. Extends
[0016](0016-receipt-import-on-device.md).

**Decision.** A pure `OnDeviceReceiptAnalyzer` turns a parsed receipt and
the store policies into suggestions, and the review screen labels where each
came from. A cloud analyser is a future option behind
`FeatureFlags.cloudReceiptAnalysis`. That flag is off, nothing reads it, and
no cloud analyser exists.

## Context

The owner reported a receipt read wrongly (a tax line taken for an item).
They asked for the app to know what each receipt does and does not say, to
learn each store's and seller's policies, and to record what it sees so the
defaults can later be improved for everyone. They chose:
- **on-device analysis only**, until consent, a backend and a privacy policy
  exist;
- a feature flag for the cloud option, so the extension is planned rather
  than retrofitted.

## Rules

- **Precedence** for a return window or a warranty:
  1. printed for the item;
  2. printed for the receipt;
  3. the user's policy for the item's seller;
  4. the user's policy for the store;
  5. the store's typical policy (`StorePreset`);
  6. nothing.

  A printed value is a fact. Everything after it is labelled as an
  assumption on the review screen ("Typical for Amazon, not from the
  receipt: check it", "Not on the receipt. 30 days is common: check
  yours").
- **Holiday windows** are labelled, not learned. A printed last day in the
  January after an October-to-December start, longer than the store's
  usual window, is shown as "holiday window" (Amazon's January 31st). It
  will never be suggested as the store's policy.
- **Gaps are shown.** The review screen says what the receipt did not
  include (store, date, return policy, warranty, prices, order number), so
  the user knows what was assumed.
- **The analyser is pure and synchronous.** It reads the parse and the
  policy book, writes nothing, and calls nothing.

## Store policies (schema v18, slice S4)

The user's own policies are kept in `store_policies`, one row per store or
per seller at a store. The key is the normalised name, so "amazon" and
"Amazon " are the same store.
- **Asked, never learned silently.** The review screen offers "Use 45-day
  returns for Costco from now on" as an *unticked* box. It appears only when
  the receipt's window or warranty is new for that store: one the user
  typed, or one printed for the whole receipt. Typical values and an item's
  own printed dates (a holiday January 31st) are never offered.
- **Saved before the purchases.** If the policy cannot be stored, nothing
  is saved and the user can untick it. This deviates from the plan's single
  transaction, which would need one repository to reach into another's
  tables. A policy saved without its purchases (if they then fail) is
  harmless: the user asked for it.
- **Read failures are not blocking.** The policies are advisory. If they
  cannot be read, suggestions fall back to typical values, which are
  labelled as such, and the error is logged.
- The item sheet's store shortcuts show the user's policies first, marked
  "(yours)", in place of the typical value for that store.

## The cloud option, when it comes

`ReceiptAnalyzer` is the seam. A cloud implementation would need all of
these before the flag may be turned on:
- explicit consent at the point of use;
- a privacy notice;
- redaction of the address and card digits before anything is sent;
- a backend that holds the key (never the app);
- the on-device analyser as the fallback when offline or declined.

Until then, `defaultReceiptAnalyzer()` returns the on-device analyser
whatever the flag says, and a test asserts the flag is off.

## Consequences

- Suggestions now explain themselves. The cost is a little more text on
  the review screen, so item facts wrap rather than being cut.
- Adding a second analyser means changing one function and its test, not
  the screen.
