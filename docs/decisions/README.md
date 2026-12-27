# Decision records

Short records of decisions that are expensive to reverse, in the format from
`engineering-standards/references/design-judgment.md` §7:

```
Decision:     What we're doing, in one sentence.
Context:      The forces — constraints, load, deadlines, existing systems.
Alternatives: What else we considered and the specific reason each lost.
Consequences: What this makes easy, what it makes hard, how we'd reverse it.
```

Recording the *losing* options matters more than recording the winner. The
winner is visible in the code forever; the reasoning is what disappears, and its
absence is why the next engineer either cargo-cults a decision or rips it out
without understanding the constraint it was solving.

## A caveat on 0001–0003

Those three describe decisions taken **before** these records existed. The
reasoning in them is **reconstructed from the code and its comments, not
recovered from the original author.** Where a record states a motive it can only
infer, it says so. They are written down because an inferred rationale that is
labelled as inferred is more useful than none — but they should be corrected by
anyone who actually knows.

## Index

| # | Decision | Status |
|---|---|---|
| [0001](0001-state-management-provider.md) | Provider + ChangeNotifier for state management | Accepted (reconstructed) |
| [0002](0002-local-persistence-drift-sqlite.md) | Drift over SQLite for local persistence | Accepted (reconstructed) |
| [0003](0003-database-singleton-and-composition-seam.md) | Database singleton, with a composition seam for tests | Amended |
| [0004](0004-invariants-in-both-app-and-schema.md) | Enforce task invariants in the app *and* the schema | Accepted |
| [0005](0005-quarantine-not-delete-in-migrations.md) | Destructive migrations quarantine rows rather than delete them | Accepted |
| [0006](0006-in-process-alarm-scheduling.md) | Alarms are scheduled in-process | Superseded by 0010 |
| [0007](0007-i18n-seam-without-localisation.md) | An i18n seam without localising | Accepted |
| [0008](0008-error-reporting-sink.md) | Errors reach the platform log, not a remote service | **Open** — needs a product decision |
| [0009](0009-audio-unsupported-on-windows-and-linux.md) | Alarm and timer sound do not work on Windows or Linux | Open — downgraded, secondary platform |
| [0010](0010-android-first-os-level-alarms.md) | Android-first: schedule alarms with the OS | Accepted |
| [0011](0011-versioning-scheme.md) | `pubspec.yaml` is the only version; the build number never resets | Accepted |
| [0012](0012-task-reminders.md) | Per-task reminders, on one OS notification schedule | Accepted |
| [0013](0013-reminder-tones.md) | A reminder rings for ten seconds, via the file | Accepted |
| [0014](0014-demo-data.md) | Sample content is flagged and filtered, never deleted | Accepted |
| [0015](0015-purchase-return-and-warranty-reminders.md) | Return and warranty deadlines, as a third notification source | Accepted |
| [0016](0016-receipt-import-on-device.md) | Receipts are read on the device, and confirmed before saving | Accepted |
| [0017](0017-alarms-ring-with-the-os.md) | Alarms, timers and ringing reminders ring with the OS, in one Alarms list | Accepted |
| [0018](0018-bundled-font-and-text-contrast-floor.md) | Inter is bundled; text has a contrast and size floor | Accepted |
| [0019](0019-feature-folders.md) | `lib/` is organised by feature, not by layer | Accepted |
| [0020](0020-phone-calendars-not-google-sign-in.md) | Calendars come from the phone, not from a Google sign-in | Accepted |
| [0021](0021-release-from-github-actions.md) | Releases are built and published by GitHub Actions, from a merged release PR | Accepted |
| [0022](0022-forms-ask-before-discarding.md) | A form with unsaved changes asks before it closes | Accepted |
| [0023](0023-receipt-analysis-and-store-policies.md) | Receipts are analysed on the device, with every suggestion's source shown | Accepted |
| [0024](0024-android-backup-database-only.md) | Android backs up the database only, end-to-end encrypted | Accepted |
