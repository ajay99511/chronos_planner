# Releasing Chronos

Three GitHub Actions workflows (ADR 0021):

| # | Workflow | Runs when | Does |
|---|---|---|---|
| 1 | `CI` (`ci.yaml`) | Every commit pushed to master, every PR | Analyze, feature-map check, tests, generated-code check; and a release build with a throwaway key that checks 16 KB alignment and the permission list |
| 2 | `Release PR` (`release-pr.yml`) | You run it from the Actions tab | Bumps the version, cuts the CHANGELOG, opens a "Release vX.Y.Z" PR |
| 3 | `Release` (`release.yml`) | That PR is merged (master gets a new version) | CI again, signed APK + AAB, tag `vX.Y.Z`, GitHub Release |

## One-time setup

You do these once, on GitHub and on your machine. None of them can be done
from the repository.

### 0. Get the workflows onto master

GitHub runs a workflow, and lists a hand-run one under **Actions**, only
from the default branch. Until the branch that adds `release-pr.yml` and
`release.yml` is merged into `master`, there is nothing to run: merge it
first, then do the steps below.

### 1. Let Actions open pull requests

GitHub → the repository → **Settings → Actions → General → Workflow
permissions**: choose **Read and write permissions** and tick **Allow GitHub
Actions to create and approve pull requests**. Save.

### 2. Put the upload key in a `release` environment

The key is the one in your local `android/key.properties` (made 2026-10-13).
Do not commit it; it goes into GitHub's secret store only. Never make a new
one: an APK signed with a different key cannot update an installed one.

Its certificate's SHA-256 is

    15:ED:46:3A:31:34:B2:1A:37:B7:A9:0A:9B:19:61:7A:BC:2F:18:BD:11:3C:61:64:3D:7E:90:33:76:E0:62:D5

The Release workflow refuses to publish an APK or AAB signed with anything
else, so a wrong file pasted into the secret fails the run instead of
shipping. Check the file you are about to encode is that key:

```powershell
keytool -list -v -keystore C:\Users\<you>\My_Products\keys\upload-keystore.jks -alias upload
```

1. **Settings → Environments → New environment**, name it exactly
   `release`.
2. Optional but recommended: under **Deployment protection rules** tick
   **Required reviewers** and add yourself. Every release then waits for
   your click before anything is built with the key or published.
3. Under **Environment secrets**, add four secrets:

   | Secret | Value |
   |---|---|
   | `ANDROID_KEYSTORE_BASE64` | The keystore file, base64-encoded (below) |
   | `ANDROID_KEYSTORE_PASSWORD` | `storePassword` from `android/key.properties` |
   | `ANDROID_KEY_ALIAS` | `keyAlias` (normally `upload`) |
   | `ANDROID_KEY_PASSWORD` | `keyPassword` |

   To encode the keystore on Windows (PowerShell), copying it straight to
   the clipboard so it never lands in a file:

   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("C:\Users\<you>\My_Products\keys\upload-keystore.jks")) | Set-Clipboard
   ```

   Paste that as the value of `ANDROID_KEYSTORE_BASE64`, then clear the
   clipboard (copy anything else).

4. Keep your offline backup of the keystore. GitHub secrets cannot be read
   back, so they are not a backup.

### 3. Protect master (recommended)

**Settings → Branches → Add branch ruleset** (or classic rule) for
`master`: require the **CI / verify** and **CI / Release build (throwaway
key)** checks to pass before merging. Direct
pushes still work for you if you leave "Restrict pushes" off; they are
checked by workflow 1 after the fact.

### 4. Optional: CI on the release PR itself

A PR opened by a workflow with the built-in token does not trigger CI on
itself (GitHub's rule). CI still runs when it is merged, and the Release
workflow runs CI again before building, so this is optional. To have CI
show on the PR too: create a **fine-grained personal access token** for
this repository only, with **Contents: read and write** and **Pull
requests: read and write**, and add it as a repository secret named
`RELEASE_PR_TOKEN`. Give it an expiry and renew it.

### 5. Update the "nothing released yet" notes

`CHANGELOG.md`'s notice is removed automatically by the first release PR.
`SECURITY.md` also says nothing is released; edit its supported-versions
table in the first release PR before merging it.

## Making a release

1. Make sure `CHANGELOG.md` → `[Unreleased]` describes what changed for
   users. The release notes are exactly that text.
2. **Actions → Release PR → Run workflow**, pick `patch`, `minor` or
   `major`, run.
3. Open the "Release vX.Y.Z" pull request it made. Read the version and
   the notes; edit the branch if anything needs fixing.
4. Merge it. The **Release** workflow starts (approve it if you set
   reviewers in step 2).
5. When it finishes, **Releases** shows `Chronos vX.Y.Z` with
   `chronos-vX.Y.Z.apk`, `chronos-vX.Y.Z.aab` and `SHA256SUMS.txt`.

If it fails after the merge, fix the cause on master and run **Actions →
Release → Run workflow**; it releases the current version if it is not
tagged yet. A version that is already tagged is never published twice.

## What users do

1. Open `https://github.com/ajay99511/chronos_planner/releases/latest` on
   the phone.
2. Download `chronos-vX.Y.Z.apk` and open it. Android asks once to allow
   installs from the browser or Files app.
3. To update, install the newer APK over the old one; data is kept,
   because every release is signed with the same key and has a higher
   build number.

The `.aab` is for uploading to Google Play later; it cannot be installed
directly.

## When a PR changes a permission

CI's release build fails with "The release APK's permissions changed" when
a plugin upgrade or a manifest edit adds or removes one. If the change is
intended, update `android/app/expected-permissions.txt` and the permissions
table in [PLAY_CONSOLE.md](PLAY_CONSOLE.md) in the same PR.

## Check that an update keeps the data

With a debug build on a phone or emulator (`adb` on PATH):

```bash
dart run tool/device_data_check.dart upgrade --apk path/to/new-debug.apk
dart run tool/device_data_check.dart reinstall --apk path/to/debug.apk  # uninstalls; asks first
```

`upgrade` installs over the top; `reinstall` backs up through Android,
uninstalls, reinstalls and lets Android restore (ADR 0024). Both compare
row counts per table and fail if any went down. Release builds cannot be
read this way (not debuggable); for them, check by eye.

## Google Play

Not yet. [PLAY_CONSOLE.md](PLAY_CONSOLE.md) lists what to decide and
declare first, starting with the signing key.

## Check a release locally first

```bash
dart tool/release.dart prepare minor   # bumps pubspec, cuts CHANGELOG
git diff                               # look, then: git checkout pubspec.yaml CHANGELOG.md
flutter build apk --release            # signs with your local key.properties
```
