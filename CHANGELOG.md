# Changelog

All notable changes to Chronos Planner are recorded here.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and
this project aims to follow [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

> **Nothing has been released yet.** `pubspec.yaml` reads `1.0.0+1`, but there
> are no tags and no published build, so every entry below is unreleased. The
> first tagged release still needs a signing key, which is deliberately not in
> this repository — see [SECURITY.md](SECURITY.md) and
> [ADR 0010](docs/decisions/0010-android-first-os-level-alarms.md).

Entries describe what changed for a *user or a caller*. Refactors with no
observable effect are left to the git history, which is where they belong.

## [Unreleased]

### Added

- **A Stores view in the Receipts tab.** Switch from Items to Stores to see
  each store and Amazon seller you buy from, with its return window and
  warranty and where each came from. It also says what that store's
  receipts usually leave out, and suggests a policy when you keep
  correcting the same one. Set or reset any store's or seller's policy,
  including stores you have not bought from yet.
- **The app notes what each receipt had, without keeping what you bought.**
  Each confirmed import leaves an anonymous record on the phone: counts,
  dates found or missing, and the policy you kept. It never holds item
  names, prices or order numbers, and at most the last 500 are kept.
  Nothing is sent anywhere. It lets the app notice patterns, such as a
  window you keep correcting for one store.
- **Your own return policy per store.** When a receipt shows a different
  window from the one the app expected, the review screen offers to use it
  for that store from now on. It is unticked, so nothing changes unless you
  ask. Later receipts from that store start with your policy, and the
  add-item sheet lists your stores first.
- **The receipt review says where every suggestion came from.** Each
  return window and warranty is marked "from the receipt", "your policy",
  "typical for Amazon, not from the receipt", or "not on the receipt".
  Amazon's January 31st holiday return dates are marked as a holiday
  window. A line at the top lists what the receipt did not include. A
  printed warranty and the seller are saved with their item.
- **Receipts are read for their policies.** A printed warranty ("1 Year
  Limited Warranty", "Warranty: 90 days"), a return policy ("90 day return
  policy", "Return by 03/01/2027") and an Amazon seller ("Sold by: …") are
  now picked up from the receipt.
- **Warranties and return windows in the unit you have them in.** A warranty
  can be entered in days, months or years ("90-day warranty", "2 years"),
  and a return window in days, weeks or months. The date under the field
  shows exactly when it ends. Existing warranties keep their end dates.
- **A calmer add/edit item form.** The form is grouped under short
  headings (What you bought, Where and when, Return and warranty,
  Reminders, More details). Store presets are one row that scrolls
  sideways instead of four rows of chips. Save stays in view while you
  scroll. The warranty field says when cover ends ("Covered until …"), as
  the return window already did. The price shows a `$` and the windows
  their units, and the character counters under each field are gone.

- **A clearer Receipts tab.** A summary card at the top says how many
  returns close this week, how much you could still get back, and the next
  deadline, in orange when one closes within three days. Each item shows a
  ring of the time left with the days in its middle, and items from one
  receipt sit together in one card. A search box (items, stores, order
  numbers) appears once you have more than six receipts, and the first
  visit offers "Read a receipt" and "Add by hand" as buttons with words.
  Screen readers can mark an item returned or kept from their actions menu,
  as a swipe does.

- **Choose any reminder sound.** Profile → Reminder sound now offers your
  phone's own notification sounds (Android's sound picker) and songs from
  your files, as well as the bundled tones. A chosen sound plays once —
  swipe the notification away to stop a long one. Your current choice is
  kept.

- **Reminders before a task ends, too.** Each task now has two reminders:
  "Before it starts" and "Before it ends", each with its own time (at the
  moment, or 5–60 minutes before), sharing Notify or Ring. Set them from the
  task's panel or when adding it; the card shows a 🏁 pill for the end one,
  and the Alarms list shows both. Plans keep them, and saving a day as a plan
  now keeps all of its reminders.
  Calendar events work the same way: a calendar's default reminder and an
  event's own can each remind before it starts, before it ends, or both.

- **Previous and next week on the schedule.** Arrows above the day strip
  page a week back or forward, and "Today" brings you back. Swiping past the
  last (or first) day of a week moves into the next (or previous) one.
  Recurring WorkPlans fill only today and later, never the past.

- **Calendar events look like your tasks, and can ring.** Events from your
  phone's calendars (every Google account on it) now sit among the day's
  tasks in time order, as cards like task cards. Tap one for its details,
  its reminder, and "Open in Calendar". Give a whole calendar a reminder in
  Profile → Calendars (bell icon) — notify or ring, 0–60 minutes before —
  or set one for a single event from its card. Reminders are off until you
  turn them on. On Android, Chronos re-checks your calendars about every
  hour while closed, once a calendar reminder is on, so an event added or
  moved in Google Calendar still reminds you on time.
  Calendar reminders also appear in the Alarms list (under All and
  Reminders) for the next three weeks, with a switch to silence just that
  event.

- **Diagnostics, for reporting a problem.** Profile → Diagnostics shows how
  many problems Chronos has noted recently, copies them so you can paste
  them into a bug report, and clears them. Only errors are noted, never what
  you did, and nothing leaves the phone unless you paste it somewhere.

- **One failure no longer breaks the rest.** If part of a screen cannot be
  shown, only that part says so ("This part couldn't be shown") and
  everything else keeps working. Unexpected errors show a short message
  instead of failing silently, and alarms that could not be set, calendars
  that could not be read, or a ring sound that could not be saved each say
  so. If Chronos cannot open its data at startup, it says so and offers to
  try again instead of showing a blank window.
  A setting or alarm order that could not be saved now says it will reset
  on restart, and Workspace says "Couldn't save that change" or "Couldn't
  load your notes. Trying again…" instead of a raw storage error; the
  message clears itself once loading recovers.

- **Your calendars on your schedule.** Profile → Calendars shows events from
  the calendars on your phone — every Google account you have added to it,
  and any other calendar account — on each day of the schedule, so you can
  plan around meetings. Choose which calendars show, per account. Tap an
  event to open it in your calendar app, to see or edit it there. Chronos
  itself never changes your calendar, and nothing leaves the phone. Android
  and iPhone.

- **Returns is now Receipts, and a receipt can hold several items.** Items
  from one receipt show together under a header with the store, date,
  order number, item count and total. Each item can have a quantity and the
  price paid, and is still returned or kept on its own. After adding an
  item, "Add another" puts the next one on the same receipt; the header's +
  does the same later. Reading a receipt saves its items as one receipt,
  with the order number, quantity and price in their own fields rather than
  in the notes. Existing items are kept as they are, each its own receipt.
  The header's pencil edits the receipt as a whole: its store and order
  number change on every item at once, and so does the date if you change
  it (deadlines move with it). A failed save changes nothing.

- **One ring sound for everything.** Profile → Ring sound sets the song
  that alarms, timers and reminders set to Ring play. Pick it once, hear it
  with "Hear it", or go back to the device's alarm sound. An item with its
  own song keeps it; every other one shows "Default · <song>" and follows
  the setting, including alarms already set.

- **A more colourful week.** Each category has its own colour family and
  emoji — 💼 Work (electric blue), 🏡 Personal (violet to pink), 💪 Health
  (emerald to lime), 🌴 Leisure (amber to orange) — on task cards, the task
  panel, the category picker and Insights, whose bars now fill in with a
  glow. Each card carries a soft wash of its colour. In the new-task form,
  priority and energy chips are coloured too, with 🔋 ⚡ 🔥 for energy.
- **Friendlier empty screens.** An empty day, list, alarm list or Returns
  tab now shows one consistent, readable card with an emoji and a hint at
  what to do next, instead of a faint icon that looked like a loading error.
- **You can feel it.** Ticking off a task gives a light tap; finishing the
  day gives a firmer one.
- **Finish your day, get confetti.** Ticking off the last task of a day
  sets off a burst of confetti and a "Day complete!" message, which
  TalkBack announces. With reduce motion on, you get the message without
  the confetti.
- **Return and warranty deadlines on the schedule.** A day that is the last
  day to return something, or the day a warranty ends, shows it as a chip
  under the day's title, so it is in view while that day is planned. Only
  live deadlines show — the same ones the Returns tab counts down — and
  sample purchases follow the sample-content switch.
- **Alarms ring like a real alarm clock.** Alarms, running timers and any
  task reminder set to ring now play their song on loop at alarm volume,
  over the lock screen, with Stop and Snooze (10 minutes), even with
  Chronos closed and after a restart. On Android they are exempt from
  battery-saving delays. Desktop keeps notifications; on iOS a closed app
  shows a notification only.
- **Repeating alarms.** Pick the days an alarm rings on (Weekdays, Weekends,
  Every day, or any days). A repeating alarm needs only a time.
- **Task reminders can ring.** On a scheduled task or a WorkPlan task,
  choose Notify (a notification) or Ring (an alarm that plays a song you pick
  until you stop it). Applying a plan keeps the choice. Existing reminders
  stay Notify.
- **One Alarms list.** The Alarms tab now lists regular alarms, this week's
  task reminders and running timers together, each labelled and with its
  own switch. Filter by kind, sort by next to ring, latest first, time of
  day or recently added, grouped Today / Tomorrow / Later. Tap to edit an
  alarm's time, days and song, or a task's reminder. Switching a passed
  one-shot alarm back on sets it for the next time that comes round.
- **Timers keep running when the app closes**, ring when they end, and show
  the right time when reopened.

- **Add purchases from a receipt.** On the Returns tab, scan a paper
  receipt, pick a photo or screenshot, import a PDF, or paste an order email
  or order page. Scanned and image-only PDFs (such as an order page saved by
  a phone scanner) are read too. Chronos reads it on the device (nothing is
  uploaded), recognises Amazon, Walmart, Target, Best Buy, Costco, Apple,
  Home Depot and Lowe's, and suggests the store's typical return window, the
  purchase date, and each item, including names that wrap over several
  lines. When the receipt prints a delivery date or a last day to return for
  an item ("Eligible through January 31, 2027"), that item uses it; items
  not yet delivered are marked. Review and edit everything, untick what you
  don't want; items already in your list start unticked. The order number,
  quantity and price go into each purchase's notes. Photo and scanned-PDF
  reading is Android and iOS only; iOS now needs 15.5 or later.
- **See the last return day as you type.** The return-window field shows the
  resulting date ("Last day to return: Fri, Jan 15, 2027") for any custom
  number of days.
- **More store presets:** Apple (14 days), Home Depot and Lowe's (90 days).
- **Deadlines use your reminder sound.** Return and warranty reminders now
  play the sound chosen in Settings, still on their own channel so muting
  one never mutes the other.
- **Returns & warranties.** A new Returns tab tracks what you bought against
  its return window and warranty. Adding one takes an item name; the date
  starts at today and the window at 30 days, both editable. The list puts the
  soonest live deadline first and says it in words ("Last day to return is
  today"). Mark an item returned or kept, edit it, or delete it with undo.
  The return deadline is the purchase (or delivery) date plus the window,
  inclusive. Database schema v13 adds the `purchases` table; existing data is
  untouched.
- **Return and warranty reminders.** With reminders on (the default for a
  new purchase), you are nudged at 9 AM a few days before the last return
  day (1, 3, 7 or 14 days — your choice), again on the day itself, and 30
  days before a warranty ends. They arrive with the app closed on Android,
  on their own notification channel ("Return & warranty deadlines"), so
  muting task reminders does not mute them. Marking an item returned stops
  everything; marking it kept stops the return reminders and keeps the
  warranty one. Sample purchases never notify.
- **Returns shortcuts and samples.** Swipe a purchase right to mark it
  returned or left to keep it, with undo. Store presets (Amazon, Walmart,
  Target, Best Buy, Costco) fill in a typical window, clearly labelled
  "check your receipt". Three sample purchases appear under the existing
  sample-content switch, including on upgraded installs; they never notify.
  ([ADR 0015](docs/decisions/0015-purchase-return-and-warranty-reminders.md))

- **Reminders ring for ten seconds and stop**, with a choice of three bundled
  tones plus your device's own notification sound. Chosen in Settings; the
  default is Chime. **Alarms are unchanged** — they keep their own sound and
  their ring-until-dismissed behaviour.
  ([ADR 0013](docs/decisions/0013-reminder-tones.md))
- **Sample content, and one switch to hide it.** Three each of notes, timers,
  alarms and checklists in the Workspace tab, alongside the three starter
  plans. One switch in Settings hides or shows all of it; hiding **filters
  rather than deletes**, so anything you edited is still there when you switch
  it back on, and your own items are never touched. Sample alarms can never
  ring. ([ADR 0014](docs/decisions/0014-demo-data.md))
- **A Settings tab**, holding the reminder sound, the default reminder time for
  new reminders, and the sample-content switch.
- **Per-task reminders.** A scheduled task can be set to notify you a chosen
  number of minutes before it starts — at start, 5, 10, 15, 30 or 60 — and the
  notification arrives with the app closed. Off by default, armed from the task
  detail panel or when adding the task, and shown as a pill on the task card so
  you can see what is armed without opening anything. A completed, deleted or
  already-started task is never reminded about. Reminders set on a WorkPlan are
  carried onto the tasks when the plan is applied.
  ([ADR 0012](docs/decisions/0012-task-reminders.md))
- **Three starter WorkPlans** on a fresh install — Weekday Essentials, Weekend
  Reset and Deep Work Day — so the plan library demonstrates what it is for
  instead of opening empty. None of them is recurring, so nothing is written
  into your week unless you apply it. Deleting them all is now permanent;
  previously they reappeared on the next launch.
- **Alarms are registered with the operating system**, so they fire with the app
  closed and survive a reboot. Previously a single in-process `Timer` armed the
  next alarm, which an Android process kill or Doze silently ended.
  ([ADR 0010](docs/decisions/0010-android-first-os-level-alarms.md))
- **Notification permission is requested when the first alarm is saved**, which
  is the first moment the request has a visible reason behind it. Declining
  leaves the alarm saved and says plainly that it will not go off.
- **Missed alarms are reported by name** instead of being disarmed in silence,
  and the schedule is recomputed against the wall clock on resume.
- **Task invariants are enforced in SQL** as well as in the app (schema v10):
  title length, `HH:MM` time format, and non-negative costs.
  ([ADR 0004](docs/decisions/0004-invariants-in-both-app-and-schema.md))
- **Accessibility**: screen-reader labels on interactive elements, WCAG AA
  contrast for accent text, minimum touch targets, and respect for the
  platform's reduce-motion setting.
- **A release-build guard**: `bundleRelease` and `assembleRelease` refuse to
  produce an artifact while the `applicationId` is still `com.example.*` or the
  build would be signed with the debug key, and say which. Override with
  `-PallowUnshippableRelease=true`.
- **Decision records** in [`docs/decisions/`](docs/decisions/) for the choices
  that are expensive to reverse, including the ones still open.
- **CI** running analyze, tests, and a check that generated Drift code is not
  stale.

### Changed

- **Adding a task: lengths are one tap, and clashes show before you save.**
  Under the start and end times, 15 min to 2 h set the end from the start.
  Moving the start keeps the length instead of leaving the end behind.
  A task that would overlap another on that day says so under the times
  before you save, not only in a message afterwards.
- **"Suggest a time" sits beside the times, keeps the task's length, and
  avoids clashes.** It moves to the nearest free time if the suggested one
  is taken, and says what it chose and why, including when there is no
  history yet to learn from.
- **The schedule marks double-booked tasks.** Unfinished tasks that overlap
  show "Overlap" beside their time, in card and list view, so a clash
  stays visible after the save message has gone.
- **WorkPlans cards say which days a plan repeats on and how many reminders
  it has**, for example "6 tasks · Repeats Weekdays · 2 reminders". Before,
  a small repeat icon was the only sign that a plan fills your week by
  itself.
- **Adding a receipt is mostly taps now.** The item sheet and the receipt
  review share one design:
  - The date is Today, Yesterday or Pick a date.
  - The return window is No returns, 14, 30, 60 or 90 days.
  - The warranty is None, 90 days, 1, 2 or 3 years.

  Each choice is one tap, with the exact field still below for anything
  else. The store is a search box that lists your stores first, then
  typical ones, with each one's return window. A line beside the Add
  button says what saving sets up ("Return by Jan 28, 2027 · No warranty"),
  and on a receipt whose items differ it says "Return dates vary by item"
  rather than one wrong date. The order number and notes fold away until
  wanted. The review shows what was read first, each item on its own card,
  with the count and total beside Add.
- **Leaving a receipt review after correcting it now asks first**, as the
  other receipt forms do, instead of dropping the corrections.
- **Your phone's Google backup now carries only your Chronos data, and only
  encrypted.** Android backs up the database that holds your plans, notes,
  receipts and settings, end-to-end encrypted with your screen lock, so a
  new or reset phone starts with them. Picked ring songs and the
  diagnostics log stay behind; alarms use the default sound until you pick
  the song again, and ring again once you open Chronos on the new phone.
  Without a screen lock, Chronos is not backed up. ([ADR 0024](docs/decisions/0024-android-backup-database-only.md))
- **More of the item form shows while typing on a small phone.** With the
  keyboard up on a short screen, the form's title and Save bar take less
  room, so the price field is no longer hidden behind Save.
- **The Receipts Add button says "Add"** where there is room for the word,
  instead of a bare +. On a narrow phone at large text it stays an icon,
  still labelled for screen readers and on long-press.
- **Saving shows a spinner.** The item form and the receipt review show
  that a save is in progress, so a slow save does not look like a tap that
  did nothing.
- **Insights moved into a new Profile tab**, which replaces the Settings tab.
  Profile opens with this week at a glance (efficiency, focus hours and peak
  hour); tapping it opens the full Insights screen, unchanged. Every setting
  is still there, below the summary.

- **Text scale is capped at 1.5** app-wide. Android and iOS allow more, but
  past roughly 1.5 a planner's density stops working at any width. Only the
  upper bound is clamped — a user who prefers smaller text gets it.
- **Layouts adapt below 360px**, which is a real device class (small Androids,
  and any phone in split-screen) rather than an edge case: tighter gutters,
  smaller headings, and the Tasks tab's sub-tabs drop to icons, which stay
  announced to a screen reader.
- **Grids size their tiles by height, not aspect ratio.** A `childAspectRatio`
  derives tile height from tile width, so the column count silently decided
  whether a card's contents fit; two grids clipped their own buttons because of
  it. Heights now scale with the text size instead.
- **The application id is now `io.github.ajay99511.chronos_planner`**, replacing
  the Flutter template's `com.example.chronos_planner`, with the iOS, macOS and
  Windows identifiers moved to match. This is a one-way door for any *published*
  build — the id cannot change later without losing the listing and every
  installed user — but nothing has been published, so it is free to make now
  and would not have been later.
- **Android is the primary platform**; Windows and Linux are secondary. This
  reversed an earlier assessment, and with it the priority of the alarm work.
  ([ADR 0010](docs/decisions/0010-android-first-os-level-alarms.md))
- **The alarm sound picker is withheld on Windows and Linux**, where `just_audio`
  has no implementation, rather than collecting a file path that would never
  play. ([ADR 0009](docs/decisions/0009-audio-unsupported-on-windows-and-linux.md))
- The Android app label is `Chronos` rather than the template's `chronosky`.
- Navigation is derived from a single feature-tab registry instead of parallel
  switch statements that could disagree.

### Fixed

- **"Suggest a time" no longer suggests midnight.** For medium- and
  low-energy tasks it picked the quietest hour of the whole day, and every
  night hour counts as quiet. It now picks within 8 AM to 7 PM, and starts
  from a sensible time per energy level when you have no completed tasks.
- **The task form's description placeholder is readable.** It was drawn at
  about 1.3:1 contrast, nearly invisible; it is now 4.6:1.
- **The Insights energy chart's hour labels no longer wrap.** "12h" was
  squeezed into 1/24 of the chart and broke over two lines on a phone,
  which also lifted the labelled bars above the others. Every bar now
  shares one baseline.
- **Screen readers can press every button they announce.** Eleven buttons,
  including "Read a receipt", "Add receipt", the notifications banner,
  every receipt form's Save and date buttons, a repeat-day toggle and the
  weekly insights card, were announced to TalkBack but did nothing on a
  double-tap. The window and warranty unit pickers now say what they are
  for ("Warranty unit, months") and open as they should.
- **Reading receipts works on Android release builds.** Photos, the camera
  and scanned PDFs (such as an Amazon order page saved on a phone) failed
  with "Could not read that receipt" on an installed app, while the same PDF
  worked on Windows. Release shrinking had removed parts of the on-device
  text recogniser; they are now kept.
- **Reading an Amazon order PDF no longer adds the tax as an item.** The
  summary's "Estimated tax to be / collected: / $5.02" wraps over three
  lines, and its last word was read as an item called "collected". Names
  wrapped at a hyphen now join as "Button-Type", and a PDF that puts
  "Sold by … Eligible through … $9.99" on one line keeps the real item
  name and its return date instead of naming the item after the seller.
- **Closing a half-filled item or receipt form no longer loses it.** The
  close button, the back gesture and a tap outside now ask "Discard
  changes?" first; an untouched form still closes at once. These sheets no
  longer close by dragging down, which could not ask. See
  [ADR 0022](docs/decisions/0022-forms-ask-before-discarding.md).
- **The Receipts summary turns orange only for a return about to close.**
  A warranty ending within three days made the card urgent while its
  headline was about returns.
- **Search no longer says "Nothing matches" when something does.** With
  matches under the other filter it says how many, and offers to show them.
- **The Receipts summary keeps the deadline when space is short.** Its
  pill reads "Next, tomorrow: <item>", so a long name is what gets cut,
  not when; pills take two lines before cutting anything.
- **The notifications-off banner is no longer cut mid-word.** The whole
  banner is now the button, with "Allow" at the end of the message, so the
  sentence gets the full width. Where even that will not fit in two lines
  (a small phone at large text) it says "Notifications are off. Allow"
  instead of "Notifications are off — dea…"; screen readers hear the full
  sentence.
- **The "notifications are off" warning after adding an item now appears.**
  The "Added … · Add another" message never timed out (a message with a
  button stays until dismissed), so the warning queued behind it never
  showed. "Added …" now clears after six seconds.
- **A mistake in the item form is shown on the field that has it.** A bad
  price, an impossible window or a missing name now outlines that field in
  red with the reason under it, and moves focus there; typing clears it.
  Before, the reason appeared only above the Save button, under a field
  that looked fine.
- **Placeholder text looks like a placeholder.** "e.g. Headphones" was drawn
  as bright as typed text, so an empty field looked filled in. Placeholders
  everywhere are now the dimmer tertiary grey, still WCAG AA.

- **Readable buttons and "Undo" everywhere.** The theme's default button,
  dialog, date-picker and field-label colours measured 2.3–3.3:1, and the
  "Undo" on most snack bars 2.0:1. They now all meet WCAG AA, whatever the
  screen. Filled buttons that use the default are a lighter indigo with
  dark text. Snack bars are the app's slate everywhere; some used to be
  white.

- **Receipts: buttons readable on the review and paste screens.** "Bought
  or delivered", "Add another item", "Add N items", "Back", "Paste" and
  "Read" were drawn in the theme's indigo, or black on indigo, at 2.8:1 to
  3.3:1 contrast; they now meet WCAG AA.
- **Receipts: a list that cannot be read no longer says "Retrying…"
  forever.** Once the automatic retries are spent it says so and offers
  "Try again".

- **The task sheet's Save button shows its label again.** "Save changes" and
  "Create task" were drawn in the same indigo as the button, so it read as an
  empty bar. The button is now light blue with dark text.
- **The app now shows its own typeface.** Release builds could never download
  the Inter font, so the installed app showed the phone's default font
  instead. Inter now ships inside the app and works offline from the first
  launch. The app grows by about 3 MB.
- **Easier to read.** Hints, timestamps, completed tasks, unchecked circles
  and other quiet text were too faint to read comfortably; they now meet
  WCAG AA contrast. No text is smaller than 11pt (some was 8pt).
- **Easier to tap and to use with TalkBack.** The WorkPlans Open/Apply
  buttons and the Workspace tabs are now full-size tap targets. The
  Workspace + button, every gradient button and a checklist item's remove
  button are announced by screen readers. The selected filter on Returns
  is readable. In the new-task form, the close button is announced and the
  Exact date / Weekdays switch is a full-size, announced button.
- **The selected tab is easy to see.** Its label in the bottom bar was a
  dim indigo (2.8:1); it is now a brighter shade on a glowing pill. The
  desktop sidebar's active tab gets the same brighter icon and a glowing
  marker.
- **Brighter blue labels.** Small blue text — This Week on Insights, the
  Reminder heading, Save, Completed, Edit and Hear it buttons, and section
  headings in Settings and task details — was a dim indigo (2.3–2.8:1). It
  now uses a lighter shade of the same blue that is easy to read.
- **Readable pills and badges.** The coloured pills on task cards (time,
  energy, category, reminder) and the Alarm / Reminder / Timer badges drew
  their words in the raw colour, as low as 2.3:1. The words and icons now
  use a lighter tint of the same colour; the coloured fill is unchanged.
- **A ringing alarm on a locked phone had to be stopped from inside the
  app.** It now shows its own screen over the lock screen, with the time,
  the alarm's name, Stop and Snooze, without unlocking or opening Chronos,
  and closes when the alarm is resolved. While the phone is in use it shows
  a banner with Stop and Snooze instead. The notification also has a proper
  alarm icon instead of a blank square.
- **Deleting a snoozed alarm let it ring once more** at the snooze time. A
  snooze is now cancelled when its alarm is deleted, when a repeating alarm
  is switched off, or when a ringing task reminder's task is deleted,
  finished or has its reminder turned off.
- **A song picked while creating an item or in the item editor** is now
  picked and saved the same way as everywhere else, with the same messages
  when a file cannot be used.
- **A timer's own sound always read as missing** on the in-app path: it
  opened the stored relative path directly instead of resolving it.
- **A picked alarm sound stopped working after a while.** The file picker
  returns a path into the app's *cache*, which Android empties whenever it
  wants storage — so a sound you chose worked when you set it and was silently
  gone days later, reported as if you had moved your own file. Picked sounds
  are now copied into app storage, stored once however many tasks use them,
  and resolved at playback. Sounds nothing references any more are reclaimed at
  startup. Picking a file that is empty, unreadable, or over 20 MB now says so
  instead of failing quietly.
- **A sample alarm could ring if you switched it on.** The operating-system
  schedule excluded sample content but the in-app path did not, so a sample
  alarm armed with a future time would have gone off while the app was open and
  stayed silent once it closed — and a past one was reported as a *missed*
  alarm for something you never created.
- **A hidden sample plan kept writing tasks into your week.** If a starter plan
  was set to repeat and sample content was then switched off, the plan vanished
  from the library while still creating tasks every day, with nothing visible
  to trace them to. Tasks already created are left alone.
- **Editing a task opened the time picker on 09:00** instead of the task's own
  start and end time. The row displaying the time was right, so the only clue
  was the dial — and confirming it without touching anything silently rewrote
  the task's times to 09:00.
- **Every screen overflowed its layout at 320px wide**, and the Tasks tab
  overflowed at 411px once the text scale reached 1.3 — an ordinary
  accessibility setting on an ordinary phone. A `RenderFlex` overflow is
  invisible in release builds, so this only showed up to someone holding the
  right device. Fixed across all five screens and now covered by 90 assertions
  (6 sizes x 3 text scales) that fail the build rather than the user.
- **Scheduled notifications could never be delivered on Android.**
  `flutter_local_notifications` requires the host app to declare the receivers
  that show a scheduled notification and restore the schedule after a reboot,
  and they were missing — so the OS fired the broadcast at the right moment and
  nothing was listening. Every alarm was silently undeliverable. The permission
  was declared, which made the gap look closed.
- **An alarm and a reminder on the same item would have cancelled each other.**
  Notification ids were derived from the bare item id, so two kinds of
  notification for one item collided by construction. Ids are now namespaced by
  kind.
- **The notification permission banner was unreadable**, and only appeared on an
  empty alarm list — so a user with one alarm and no permission was told
  nothing. It now appears on both the Tasks and Schedule tabs whenever delivery
  is blocked, and its action meets WCAG AA contrast (it measured 2.18:1).
- **Foreign keys were never enforced.** SQLite defaults `PRAGMA foreign_keys` to
  *off* for every new connection, so the schema's relationships were decorative
  and orphaned rows could accumulate. They are now enabled on open, and
  pre-existing orphans are swept on migration.
- **A failed save looked exactly like a successful one** in the new-item sheet:
  the write was never awaited, so a rejection set an error message while the
  sheet closed. Failures now keep the sheet open and say why.
- **The v8 duplicate-day merge could strand tasks irreversibly.** It now fails
  closed and keeps a backup, and destructive migration steps quarantine rows
  rather than delete them.
  ([ADR 0005](docs/decisions/0005-quarantine-not-delete-in-migrations.md))
- **Task invariants were only checked by `assert`**, which the AOT compiler
  strips — so release builds enforced nothing.
- **`Error`s escaped the `Result` envelope**, because Dart's `Error` does not
  implement `Exception` and the repository guards only caught the latter.
- **Uncaught errors were discarded in release builds**; they now reach the
  platform log. Where they go beyond that is still open
  ([ADR 0008](docs/decisions/0008-error-reporting-sink.md)).
- **A silent alarm was indistinguishable from a muted device.** The reason is
  now reported, and an unsupported platform is no longer described as a missing
  file.
- A dropped alarm stream resubscribes with bounded backoff instead of ending
  scheduling for the session; the same retry in `TodoProvider` is now
  cancellable and bounded.
- `TextEditingController`s in dialogs were not disposed when the route popped.
- Structural equality and `hashCode` disagreed on models with collection fields,
  which breaks any set or map keyed by them.
- The schedule screen crashed on Android, and migrations failed on first run.

### Performance

- `ScheduleView` rebuilds are scoped with content-comparing `Selector`s, rather
  than rebuilding the tree on every provider notification.
- The per-day task read in `getUpcomingDays` is batched into one query instead of
  one per day.
- `getSortedTasks` is memoized rather than re-sorting on every build.
- 390 lines of dead code removed.

### Security

- A release is refused unless both the APK and the App Bundle are signed
  with the upload key itself (its certificate is pinned in `release.yml`),
  so an installed copy can always be updated by the next one.
- Every GitHub Action is pinned to a commit, and CI builds the release APK
  on every pull request, failing if it asks for a permission not listed in
  `android/app/expected-permissions.txt` or a native library is not 16 KB
  aligned.
- Foreign-key enforcement and schema-level invariants close the paths by which
  invalid or orphaned rows entered the database.
- Android permissions are declared explicitly and individually justified in
  `AndroidManifest.xml`, rather than inherited silently from plugins.

### Known limitations

Deliberate, and recorded rather than hidden:

- **Notification delivery, reboot survival and permission denial are not
  verified on a device.** Every decision behind the platform seam is unit
  tested; the platform itself is not. The required checklist is in
  [docs/TASK_REMINDERS_DESIGN.md §8](docs/TASK_REMINDERS_DESIGN.md). Treat
  on-device verification as required before any release.
- **At most 48 notifications are held with the OS at once**, soonest first. iOS
  keeps only 64 pending local notifications and recent Android caps an app's
  alarms; a full week of plans with a reminder on every block can reach either.
- **A reminder has no "Done" or "Snooze" action**, and tapping it opens the app
  rather than the task. Both need a background isolate with its own database
  connection ([ADR 0012](docs/decisions/0012-task-reminders.md)).
- **Reminders apply to scheduled tasks only**, not to notes or checklists, which
  have no due moment to count back from.
- A **custom** alarm sound cannot play on Windows or Linux
  ([ADR 0009](docs/decisions/0009-audio-unsupported-on-windows-and-linux.md));
  alarms there arrive as a system notification.
- There is **no remote crash reporting**
  ([ADR 0008](docs/decisions/0008-error-reporting-sink.md)).
- The app ships **one locale**, behind a seam that keeps adding a second local
  ([ADR 0007](docs/decisions/0007-i18n-seam-without-localisation.md)).
- `INTERNET` and `ACCESS_NETWORK_STATE` are merged into the manifest by
  `just_audio`, although the app makes no network calls.

[Unreleased]: https://github.com/ajay99511/chronos_planner/commits/master
