# Google Play listing images

Made by `test/tool/play_store_snapshots_test.dart`: the real Chronos
screens (its theme, widgets and bundled Inter font) on invented data,
inside a marketing frame, drawn headlessly by `flutter test`. No emulator,
no personal data, no real people, stores or brands. Emoji are drawn with
Noto Color Emoji (SIL OFL 1.1), as on an Android phone.

All are 24-bit PNG without alpha, as Play requires, and well under its
8 MB limit.

| File | Size | Play Console slot | Shows | Headline |
|---|---|---|---|---|
| `00_feature_graphic_1024x500.png` | 1024 × 500 | Feature graphic | Logo, promise, three capabilities, Schedule and Receipts screens | Plan your days. Keep every receipt. |
| `01_schedule_week_at_a_glance.png` | 1080 × 1920 | Phone screenshot 1 | Schedule: the rolling week, today's tasks with energy and reminders | Your whole week, at a glance |
| `02_add_task_in_seconds.png` | 1080 × 1920 | Phone screenshot 2 | The New Task sheet: length chips and a suggested free time | Add a task in seconds |
| `03_receipts_return_windows.png` | 1080 × 1920 | Phone screenshot 3 | Receipts: countdowns to the last return day, refundable total | Never miss a return window |
| `04_scan_receipt_on_device.png` | 1080 × 1920 | Phone screenshot 4 | Review receipt: what was read, where each value came from | Scan a receipt. We do the typing. |
| `05_insights_energy_peaks.png` | 1080 × 1920 | Phone screenshot 5 | Insights: energy by hour, time by category | See when you work best |
| `06_alarms_that_ring.png` | 1080 × 1920 | Phone screenshot 6 | Alarms list: repeating alarms, one turned off | Alarms that actually ring |
| `07_workplans_reusable_days.png` | 1080 × 1920 | Phone screenshot 7 | WorkPlans: saved day templates | Reuse your perfect day |
| `08_personalize_reminder_sounds.png` | 1080 × 1920 | Phone screenshot 8 | Profile: this week's stats, reminder sounds | Make it sound like you |
| `09_tablet_schedule.png` | 1920 × 1200 | 10-inch tablet screenshot 1 | Sidebar and two-column schedule | More room to plan |
| `10_tablet_receipts.png` | 1920 × 1200 | 10-inch tablet screenshot 2 | Receipts on a big screen | Deadlines, in one view |

Chronos has one (dark) theme, so there is no light-mode slide.

## Regenerate

```bash
touch snapshots/.regenerate
flutter test test/tool/play_store_snapshots_test.dart
rm snapshots/.regenerate
```

The test skips itself in CI and whenever every file here already exists,
so ordinary `flutter test` runs never rewrite these. To preview changes
without touching this folder:

```bash
flutter test test/tool/play_store_snapshots_test.dart --dart-define=SNAP_OUT=/some/other/dir
```

The first run downloads Noto Color Emoji (about 10 MB, pinned to v2.047)
into `.dart_tool/store_snapshots/`, which git ignores.

The dates are relative to the day they are made ("5 days left to
return"), and the status bar always reads 9:41 and 100 %. The copy is in
the test file (`_phoneSlides`, `tabletSlides`); the data is in
`test/tool/store_snapshots/synthetic_world.dart`.

Before uploading, look at each image: a change to a screen changes its
screenshot, and nothing checks that the result still reads well.
