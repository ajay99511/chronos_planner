# Chronos Planner — Features

What the app does, written for someone using it. Every statement here was
checked against the code. **Where each feature is implemented**, its tests and
the decisions behind it are in the [feature map](features/FEATURE_MAP.md),
which CI keeps current. When a feature changes, update its entry in
[`features/features.yaml`](features/features.yaml) (CI enforces that) and the
matching section here.

Chronos is a **time-blocking** planner. Instead of keeping a checklist, you
give each piece of work a time slot. It is built Android-first: reminders and
alarms reach you with the app closed.

---

## Plan the week

### Rolling-week schedule — *Schedule tab*

- Always shows **the next seven days, starting today**. Missing days are
  created automatically, and the view rolls forward when the date changes
  (including when the app resumes after midnight).
- **Tasks** have a title, an optional description, a start and end time, a
  category (Work, Personal, Health, Leisure), a priority and an energy level
  (each Low/Medium/High), and an estimated cost.
- **Overlapping tasks are flagged** when you add or edit one, including when
  you add a task to several days at once.
- Mark tasks done, edit them, duplicate them, or delete them. A delete can be
  **undone** from the snackbar.
- **Sort** earliest-first or latest-first. Your choice is remembered.
- **Search this week's tasks** by title or description.
- Swipe left or right to move between days.
- **Suggested start time:** when adding a task, Chronos can suggest a time
  based on when you have completed tasks of that energy level before (see
  *Insights*).

### WorkPlans — *WorkPlans tab*

- Reusable day plans: a named set of tasks with time slots.
- **Apply** a plan to chosen days this week, or set it to **recur** on
  weekdays. Applied tasks remember which plan they came from.
- **Reminders set on a plan's tasks carry over** when the plan is applied.
- A fresh install comes with three starter plans: *Weekday Essentials*,
  *Weekend Reset* and *Deep Work Day*. None of them recurs, so nothing is added
  to your week until you apply one. Deleting them is permanent.

## Get it done

### Workspace — *Tasks tab*

Four kinds of item, each on its own sub-tab: **Notes**, **Timers**,
**Alarms** and **Lists** (checklists). Each item has its own detail screen.
Alarms can be sorted by soonest, latest, newest or oldest.

### Timers

- Start a timer item for a full-screen countdown. The screen stays awake while
  it runs, and the item's sound plays when it ends.

### Alarms

- **Fire with the app closed and survive a reboot.** They are registered with
  the operating system.
- While the app is open, an alarm rings in-app until you dismiss it.
- **Missed alarms are reported by name** when you return to the app, not
  silently disarmed.
- Notification permission is requested when you save your first alarm. If you
  decline, the alarm is still saved, and the app says plainly that it will not
  go off.
- **Custom sounds:** pick any audio file. Chronos keeps its own copy, so
  moving or deleting the original does not break the alarm.
- Limitation: alarm and timer sound does not play on Windows or Linux.

### Focus mode

- Swaps the app for a compact view of your current task. On Windows, macOS
  and Linux it also shrinks the window to an always-on-top corner panel.
  Offered on wide layouts.

## Be reminded

### Per-task reminders

- Any scheduled task can notify you **at its start, or 5, 10, 15, 30 or
  60 minutes before**, and the notification arrives with the app closed.
- Off by default. Turn one on from the task detail panel or while adding the
  task. Tasks with a reminder show a pill on their card.
- Completed, deleted or already-started tasks are never reminded about.

### Reminder sound

- A reminder rings for **ten seconds** and stops. Choose from three bundled
  tones (Chime is the default) or your device's own notification sound, and
  preview the tone in Settings. Alarms keep their own sound and ring until
  dismissed.

## Returns & warranties — *Returns tab*

- Add a purchase with just a name; the date starts at today (purchase **or
  delivery** — many online stores count from delivery) and the return window
  at 30 days. Store, warranty and notes are optional.
- The last day to return is the start date plus the window, **inclusive**: 30
  days from December 1st ends on December 31st.
- **Active** lists purchases with a return still open or a warranty still
  running, soonest deadline first; **Closed** holds the rest.
- Mark returned (ends everything, warranty included) or kept (ends the return,
  keeps the warranty); undo a delete from the snackbar.
- **Reminders** (on by default): 9 AM a chosen 1–14 days before the last
  return day, 9 AM on the last day, and 9 AM 30 days before a warranty ends.
  Delivered by the OS with the app closed on Android, on a dedicated
  "Return & warranty deadlines" channel. A purchase added late gets only the
  reminders still ahead of it.
- Swipe right to mark returned, left to keep, with undo (also in each row's
  menu). Store presets fill a typical window — labelled "check your receipt".
- Sample purchases follow the one sample-content switch and never notify.
- **Add from a receipt** (receipt button beside +): scan a paper receipt or
  pick a photo/screenshot (Android, iOS), import a PDF invoice, or paste an
  order email. Read on the device, never uploaded. A review screen shows the
  recognised store and its typical window, the date, and each item — all
  editable; items already tracked start unticked; nothing is saved until
  "Add N purchases". Order number, quantity and price go into the notes.
- Any custom return window from 1 to 365 days; the field shows the resulting
  last return day as you type.
- Reminder sound: deadlines use the sound chosen under Profile → Reminder
  sound, on their own channel.

## Reflect

### Insights — *Profile tab → weekly summary*

- A summary card on Profile shows efficiency, focus hours and peak hour;
  tapping it opens the full screen.

- **Focus hours**, **peak hour**, **tasks done** and an **efficiency** score
  for the week.
- **Category distribution** and **daily progress** across the week.
- Energy peaks learned from your completed tasks drive the suggested start
  time when adding a task.

## Configure

### Settings — *Profile tab*

- Reminder sound, the default reminder time for new reminders, and the sample
  content switch.

### Sample content

- Three each of sample notes, timers, alarms and checklists sit alongside the
  starter plans, so a new install shows what each part is for.
- **One switch hides or shows all of it.** Hiding filters rather than deletes:
  your edits to samples survive, your own items are never touched, and sample
  alarms can never ring.

## Throughout the app

- **Accessibility:** screen-reader labels, WCAG AA contrast for accent text,
  minimum touch targets, and respect for the system's reduce-motion setting.
- **Responsive layouts** from small phones (below 360px wide) to desktop.
  System text size is honoured up to 1.5×.
- **Your data stays on the device.** Everything is stored locally in SQLite.
  There is no account and no sync.

---

## Ideas under consideration

These are product ideas carried over from an earlier version of this page.
None of them is scheduled. The old quarter-by-quarter roadmap has been removed
because its dates had passed.

- Calendar integration
- Export / import of plans and data
- Themes (beyond the current dark glass design)
- Keyboard shortcuts on desktop
- Pomodoro-style focus sessions
- Richer analytics and habit tracking
- AI-assisted planning suggestions

Request a feature through the
[feature request template](../.github/ISSUE_TEMPLATE/feature_request.yml).
