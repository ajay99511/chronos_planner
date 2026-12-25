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
