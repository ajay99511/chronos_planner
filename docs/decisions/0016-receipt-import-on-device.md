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

## Amendment (2026-12-04): image-only PDFs, retailer templates, printed dates

The first two real samples both failed. Each was an Amazon order page saved
by a phone scanner as a PDF holding one JPEG and no text layer, so PDFium
returned nothing. Even with text, the parser would have failed: names wrap
over three lines, three columns sit side by side, delivery dates have no
year, and "amazon.com" never appears. What changed:

- **Image-only PDFs are OCR'd.** When a PDF's text layer has fewer than 40
  characters, each page is rendered to a temporary PNG, read by ML Kit, and
  deleted. Mobile only; desktop says the PDF is a scan and offers paste.
- **Columns and paragraphs from OCR geometry.** `rowsFromFragments` now
  splits a row where the gap is wider than 2.5 line-heights, unless the
  right-hand fragment is a value (so a till slip's name still pairs with its
  price), and emits a blank line for a vertical gap taller than a line.
- **One engine, one template per retailer.** `receipt_parser.dart` holds the
  shapes every receipt shares: single-line items, name blocks wrapping up to
  three lines above a bare price, details in between, "Delivered …" and
  "Arriving …" section headings, refunded and cancelled sections (skipped),
  and a printed last day to return. `retailer_templates.dart` holds, as data,
  only what is specific to a retailer: identifiers, layout hints (two
  identify a retailer without its name), the order-number format, and
  boilerplate to ignore. Adding a retailer is one entry and one fixture test.
- **Printed dates win.** An item's own delivery date becomes its start date,
  and a printed return date becomes the window that ends on exactly that
  day (`printedWindowDays`). A yearless date is read against the order date.
  Items not yet delivered start from the order date, which is the earlier,
  safer deadline, and are marked on the review screen.
- **Real fixtures.** `amazon_order_page_test.dart` replays both samples as a
  line-level OCR engine read them, geometry and misreads included, with
  personal details replaced.

Still unverified here: ML Kit's output on these pages (the fixtures came from
the Windows OCR engine, which returns the same line-and-box structure) and
PDF page rendering on a device.

## Amendment (2026-12-24): printed warranties, return statements and sellers

Plan 0003 slice S2. The parser now reads three more things:

- **A warranty for an item**, from a line in its block ("1 Year Limited
  Warranty", "Warranty: 90 days", "3 YR PROTECTION PLAN") or from its name
  ("Robot Vacuum with 2-Year Warranty"). A line that is only a warranty
  statement is a detail, never part of the name. Lengths come as digits or
  words, in days, months or years. "Lifetime" has no length and is ignored,
  as is anything over twenty years.
- **Policies for the whole receipt**: a stated window ("90 DAY RETURN
  POLICY", "within 30 days", "14 days to return"), a printed "Return by"
  date, and a warranty. These are only taken from lines that are not part
  of an item, so one item's details never become the receipt's policy.
- **The seller**, from "Sold by: X", including the merged PDF line. A
  seller that is the store itself ("Amazon.com Services LLC") is dropped.

Every value is still a suggestion for the review screen. Adding a field
changed the expected output of existing fixtures only by adding their
sellers; no name, price or date changed.

## Amendment (2026-12-26): release builds need ML Kit keep rules

On the owner's phone, importing a PDF failed while the same PDF worked in the
Windows app. The cause was R8, not the parser. ML Kit finds its component
registrars and recogniser internals by reflection, so release shrinking
stripped their constructors. Logcat showed:
- `NoSuchMethodException: …CommonComponentRegistrar.<init>`;
- then a `NullPointerException` from the recogniser.

Every path that uses OCR failed in release:
- the camera;
- photos;
- PDFs with no text layer. Amazon order pages saved on a phone are images,
  so they fell into this case.

Windows reads only text layers and never runs ML Kit, and debug builds are
not shrunk, so neither showed the problem.

**Fix.** `android/app/proguard-rules.pro` keeps `com.google.mlkit.**`, the
`mlkit_*` internals, and the no-argument constructor of every
`ComponentRegistrar`. `test/tool/android_release_rules_test.dart` pins those
rules.

**Verified (2026-12-26).** On an Android 16 emulator, with a signed release
APK:
- a text-layer PDF (the owner's order) gave 5 items;
- an image-only PDF of a redacted order gave 2 items, with sellers and
  holiday return dates;
- a photo was read by OCR.

**Rule for the future.** Any plugin that uses reflection must be tried in a
release build on a device before it counts as working.
