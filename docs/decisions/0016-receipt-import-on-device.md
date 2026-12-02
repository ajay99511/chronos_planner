# 0016 — Receipts are read on the device, and confirmed before saving

**Status:** Accepted. Extends [0015](0015-purchase-return-and-warranty-reminders.md).

**Decision:** The Returns tab can add purchases from a receipt: a photo of
a paper receipt or a screenshot (on-device OCR, Android and iOS), a PDF
invoice (text layer, every platform but web), or pasted order-email text
(every platform). A pure-Dart heuristic parser suggests the store, date, order
number and items; **a review screen sits between the parser and the
database**, and nothing is saved until the user confirms. Nothing about a
receipt leaves the device.

## Context

The ask was to "add in the products from the receipt or invoices from Amazon,
Walmart and other retailers successfully — smart creation of products". The
product owner chose photo, paste **and** PDF over the lighter options,
accepting three new dependencies.

Receipts have no standard. A till slip, an order email and an invoice PDF lay
the same facts out in three incompatible ways, and OCR adds its own errors.
No parser can be right every time, so the design goal is: right most of the
time for the major US retailers, never wrong *silently*.

## Choices

| Question | Chosen | Rejected, and why |
|---|---|---|
| Where OCR runs | **On device**, ML Kit's bundled Latin model (`google_mlkit_text_recognition`) | A cloud OCR or LLM API: better accuracy on messy photos, but a receipt carries address, card digits and purchase history; sending it off-device needs consent, a privacy policy, a backend and a per-call cost. Revisit only with all of those. |
| PDF text | **`pdfrx`** (PDFium, BSD-3, every native platform) | `syncfusion_flutter_pdf`: commercial licence obligations. `read_pdf_text`: unmaintained, mobile-only. |
| Photos | **`image_picker`** (camera and gallery) | A live camera view with edge detection: more polish, much more code and a camera permission; the system camera UI is enough for v1. |
| Parsing | **Heuristics in pure Dart**, tuned on real layouts, unit-tested | A model per retailer: brittle to layout changes and still heuristic underneath. |
| Columns in photos | **Rebuild printed rows from OCR geometry** (`ocr_layout.dart`) | Reading ML Kit's blocks in order: names and prices arrive in separate column blocks and cannot be paired. |
| Saving | **Review screen; every field editable; duplicates unticked** | Auto-saving the parse: one wrong date silently produces a wrong deadline, the exact failure the feature exists to prevent. |
| Price | **In the notes** ("Order … · Qty 2 · $198.00") | A price column: schema v13 deliberately has none (plan Q9); the price is for the return desk, not for arithmetic. |
| Share-to-app from an email client | **Deferred** | Needs another plugin and an Android intent filter; paste covers the same text for now. |

## Consequences

- **APK size grows** by the ML Kit Latin model and PDFium native libraries
  (several MB per ABI). Measure on the first release build.
- **iOS minimum rises to 15.5**, which ML Kit requires (pdfrx needs 15).
  Camera and photo-library usage strings are in `Info.plist`.
- **Android release builds** need `android/app/proguard-rules.pro`: ML Kit
  references its non-Latin recognisers as compile-only, and R8 otherwise
  fails on the missing classes.
- **Picked copies are deleted** from the app cache once read; a path outside
  the cache (the user's own file) is never touched.
- **Desktop** offers PDF and paste only; OCR is mobile-only.
- **Unverifiable here:** camera capture, OCR quality on real photos, PDFium
  extraction and the iOS build all need a device. The parser, the row
  rebuild and the whole review flow are covered by tests.
