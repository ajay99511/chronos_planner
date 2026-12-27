# 0021 — Releases are built and published by GitHub Actions, from a merged release PR

**Status:** Accepted.

**Decision:** A release is a pull request. The *Release PR* workflow, run by
hand, bumps `pubspec.yaml` and moves the CHANGELOG's `[Unreleased]` entries
under the new version, and opens a "Release vX.Y.Z" PR. Merging it starts
the *Release* workflow: full CI, a signed APK and App Bundle, a `vX.Y.Z`
tag, and a GitHub Release whose notes are that CHANGELOG section. Direct
commits to master keep running CI only.

## Context

Nothing had been released (CHANGELOG, SECURITY.md): builds were made by hand
on one machine with the upload key next to it. Users need a place to
download the app, and each release needs to be the same steps every time.

## Rules

- **The merge is the decision.** Nothing is published by a push alone: the
  Release workflow acts only when master's version has no tag yet, which
  only a merged release PR (or a hand edit of the version) produces. An
  optional reviewer on the `release` environment adds one more click.
- **Never debug-signed.** The upload key lives in the `release`
  environment's secrets (base64 keystore, passwords, alias). Missing
  secrets fail the run; `-PallowUnshippableRelease` is never passed; the
  APK's signer is checked before publishing.
- **Notes come from the CHANGELOG.** A release with an empty
  `[Unreleased]` is refused by `tool/release.dart`.
- **The build number always rises**, so an installed APK updates in place.

## Trade-offs

- The upload key now exists in GitHub's secret store as well as on the
  owner's machine. It is scoped to one environment, used by one job, and
  written outside the checkout; losing control of GitHub would still expose
  it. Google Play App Signing limits the damage: an upload key can be reset.
- APKs outside a store mean users allow "install unknown apps" once, and
  get updates only by downloading again; there is no auto-update.
- A PR opened with the default token does not run CI until merged, unless a
  `RELEASE_PR_TOKEN` is added (docs/RELEASING.md).

## Amendment (2026-12-26): CI builds the release APK, actions are pinned

- **Every PR builds the release APK**, signed with a key made for that run
  (never the upload key, never `-PallowUnshippableRelease`), so the release
  guard, R8 and the bundled native libraries are exercised before a merge,
  not first in the Release workflow. It fails when a native library is not
  16 KB aligned or the permissions differ from
  `android/app/expected-permissions.txt`. It cannot prove the app runs:
  the ML Kit failure of 2026-12-26 built cleanly and failed only on a phone
  (ADR 0016 amendment).
- **The release checks the upload certificate itself** (its SHA-256 is in
  `release.yml`), on the APK with `apksigner` and on the AAB with
  `keytool`. The earlier "not the debug key" check read the APK with
  `keytool`, which cannot see a v2-only signature, so it could never fail.
- **Actions are pinned by commit SHA**, with the version in a comment, so a
  re-pointed tag cannot change what runs next to the signing key.
  Dependabot's monthly github-actions update moves the pins.
