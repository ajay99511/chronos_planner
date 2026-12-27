# Dependencies

This document tracks all direct dependencies in the `chronosky` application.

## App Dependencies

| Package | Version | Purpose | Last Reviewed |
|---|---|---|---|
| `flutter` | SDK | UI Toolkit | 2026-05-29 |
| `flutter_localizations` | SDK | Internationalisation delegates | 2026-05-29 |
| `cupertino_icons` | ^1.0.8 | Default icons | 2026-05-29 |
| `provider` | ^6.1.1 | State management | 2026-05-29 |
| `shared_preferences` | ^2.2.2 | Preferences storage (pending removal) | 2026-05-29 |
| `intl` | ^0.20.2 | Date/number formatting | 2026-05-29 |
| `uuid` | ^4.3.3 | ID generation | 2026-05-29 |
| `drift` | ^2.31.0 | Local reactive database | 2026-05-29 |
| `sqlite3_flutter_libs` | ^0.5.0 | SQLite binaries | 2026-05-29 |
| `path_provider` | ^2.1.0 | Directory paths | 2026-05-29 |
| `path` | ^1.9.0 | Path manipulation | 2026-05-29 |
| `window_manager` | ^0.5.1 | Desktop window manipulation | 2026-05-29 |
| `file_picker` | ^8.0.0 | File selection for tasks/notes | 2026-05-29 |
| `just_audio` | ^0.9.40 | Audio playback | 2026-05-29 |
| `google_mlkit_text_recognition` | ^1.0.3 | On-device receipt OCR, Android/iOS (ADR 0016) | 2026-12-01 |
| `image_picker` | ^1.2.4 | Receipt photo from camera or gallery (ADR 0016) | 2026-12-01 |
| `pdfrx` | ^3.0.0 | Text from PDF invoices via PDFium (ADR 0016) | 2026-12-01 |
| `device_calendar_plus` | ^0.12.0 | Read the phone's calendars (every account on it) for the schedule, Android/iOS (ADR 0020) | 2026-12-18 |

## Dev Dependencies

| Package | Version | Purpose | Last Reviewed |
|---|---|---|---|
| `flutter_test` | SDK | Testing framework | 2026-05-29 |
| `mocktail` | ^1.0.0 | Mocking library for tests | 2026-05-29 |
| `flutter_lints` | ^6.0.0 | Dart linter rules | 2026-05-29 |
| `drift_dev` | ^2.31.0 | Drift code generator | 2026-05-29 |
| `build_runner` | ^2.4.0 | Build system | 2026-05-29 |
| `flutter_launcher_icons`| ^0.14.3 | Launcher icon generation | 2026-05-29 |
