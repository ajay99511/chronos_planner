# 0018 — Inter is bundled; text has a contrast and size floor

**Status:** Accepted.

**Decision:** Inter ships inside the app as a `pubspec.yaml` font family
(`assets/fonts/`, one static file per weight used, SIL OFL 1.1) and
`google_fonts` is removed. Text never uses a colour below WCAG AA on the
app's surfaces (`AppColors.textTertiary` is the quietest tier) or a literal
size below 11 (`AppTextStyles.minFontSize`). Every primary tab is tested
against Flutter's tap-target, text-contrast and labelling guidelines.

## Context

- `AppTextStyles` drew every style through `GoogleFonts.inter`, which
  downloads the font on first use. Only the debug and profile manifests
  declare `INTERNET`; the release build does not, and nothing else in
  Chronos goes online (receipts are read on the device — ADR 0016). So in
  every shipped APK the download failed and the app drew Roboto. The design
  was never seen by a user.
- 57 text and control colours used `Colors.white24`, `white30` or
  `white38`: 2.2, 2.7 and 3.5:1 on `AppColors.surface`. AA needs 4.5:1 for
  text and 3:1 for control outlines (the unchecked task circle, the
  repeat-day ring).
- 35 font sizes were 8–10.
- `accessibility_test.dart` ran the guidelines on the Schedule tab only.
  Extending them to the other tabs found a 36dp WorkPlans button row, 39dp
  Workspace tabs, a 1.9:1 selected chip label on Returns, an unlabelled
  "new item" button (`NeoButton` had no button semantics at all) and a 16px
  unlabelled checklist remove button.

## Options

**Font.**

- *A — Add `INTERNET` to the release manifest.* Keeps `google_fonts`, but
  adds a network permission to an app whose privacy story is "nothing leaves
  the device", for a font, and still shows Roboto on first launch offline.
- *B — Bundle the files for `google_fonts` to find as assets.* Works on
  device, but `google_fonts` then also loads real glyphs in widget tests,
  where they are anti-aliased: the contrast guideline measured 1.1:1 on text
  that is 7:1, so every contrast test became noise.
- *C — Declare Inter as a normal font family (chosen).* Works offline from
  the first frame, removes a dependency, and widget tests keep the
  deterministic test font, as they do for any declared family.

**Contrast.** Raising alpha per call site would have kept 57 independent
choices; one named tier (`textTertiary`, `#8B98AD`, 6.1:1 on the background,
5.0:1 on surfaces) makes the quiet tier a design decision with one owner.

## Consequences

- APK grows by about 2.9 MB (seven weights). Dropping ExtraLight and Black,
  each used once, would save about 0.8 MB if size ever matters more.
- A new `FontWeight` with no file renders as a synthesised weight on device.
  `test/design_system/min_font_size_test.dart` fails until the file is added and
  declared.
- The same test fails on any `fontSize` literal under 11 or any
  `Colors.white24/30/38` in `lib/`. Disabled controls are exempt from WCAG
  contrast and may use other dim colours.
- Inter's licence is registered with `LicenseRegistry` at startup
  (`AppTheme.registerFontLicenses`), as the OFL requires.
