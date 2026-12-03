# Release runbook

Everything needed to turn a verified build into an installable one, per platform.
[`.github/workflows/ci.yml`](workflows/ci.yml) already contains the build
jobs and reads the secret and variable names below; this document is the one-time
setup that arms them.

Nothing here is required to *run* the app. Building from source needs only the
Flutter SDK; see the documentation's Installation page.

## 1. App icon

The master is the vector `assets/brand/ann-icon.svg`. To regenerate every
platform's icons from it:

```bash
uv run --no-project --with pymupdf --with pillow python tool/build_brand_assets.py
dart run flutter_launcher_icons   # config is in pubspec.yaml
```

Commit the generated files under `assets/`, `docs/_static/`, `android/`, `ios/`,
`macos/`, `windows/msix/` and `windows/runner/resources/`. The tool has no Linux
support; the Linux window icon is set by hand in `linux/runner/my_application.cc`
from the bundled asset. The MSIX tiles are rendered from `logo_path` at packaging
time, so none are committed.

`assets/store/play_store_icon_512.png` is the high-resolution icon the Play
Console listing asks for, and `ms_store_box_art_2160.png` and
`ms_store_tile_300.png` beside it are the 1:1 box art and app tile icon of the
Partner Center Store logos; upload them by hand.

The store screenshots come from the docs screenshot generator, with the same
synthetic visit: 1080x1920 for Play phones, and 2560x1440 for Play tablets and
the Microsoft Store. For the App Store, `iphone_*` are 1320x2868, the 6.9-inch
iPhone size; `ipad_*` are landscape 2752x2064, the 13-inch iPad size; and
`mac_*` are 2880x1800 for the Mac. App Store Connect scales the iPhone and iPad
sets down for smaller displays. The same run renders the 1024x500 Play feature
graphic and the 1440x2160 poster art of the Partner Center Store logos.
None has an alpha channel, which Play rejects, and none is committed:

```powershell
$env:STORE_SCREENSHOT_DIR = "build/store_screenshots"
flutter test test/docs/screenshots_test.dart
```

## 2. Android signing (signed APK on the GitHub Release)

**The gradle side is already wired.** `android/app/build.gradle.kts` reads the
signing config from `android/key.properties` if present, otherwise from the
`ANDROID_KEY_ALIAS` / `ANDROID_KEY_PASSWORD` / `ANDROID_STORE_PASSWORD`
environment variables plus a keystore at `android/app/upload-keystore.jks`,
which is exactly where the CI job decodes it. With neither configured it falls
back to the **debug** key and says so in the build log.

That fallback matters: a debug-signed APK installs and runs, so it is fine for
this week's testing, but it is not distributable. Play rejects it, and a device
that installed it cannot later be upgraded by a properly signed build. It has to
be uninstalled first, taking its data with it. So sign before handing a build
to anyone else.

**Generate an upload keystore** (keep the `.jks` OUT of git; already gitignored):

```bash
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 \
  -validity 10000 -alias upload
```

**Local builds**: create `android/key.properties` (gitignored):

```
storePassword=<store password>
keyPassword=<key password>
keyAlias=upload
storeFile=<absolute path to upload-keystore.jks>
```

**GitHub secrets**: `ANDROID_KEYSTORE_BASE64` (`base64 -w0 upload-keystore.jks`),
`ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`, `ANDROID_STORE_PASSWORD`. The CI
android job reads all four. Set them and `flutter build apk --release` is signed,
attached to the Release for sideloading, and the `.aab` alongside it is ready for
Google Play.

Confirm which key a build actually used:

```bash
# apksigner, NOT `keytool -printcert -jarfile`: keytool reads only the v1 JAR
# signature and reports "Not a signed jar file" for the v2/v3-only APK that
# Flutter produces. apksigner understands every scheme and ships in the
# Android SDK build-tools.
apksigner verify --verbose --print-certs \
  build/app/outputs/flutter-apk/app-release.apk
```

The debug key is issued to `CN=Android Debug`. Anything else means it is signed
with yours. CI runs this on every build and prints the certificate DN and its
SHA-256 to the run summary, so you can eyeball across releases that the upload
key never changed; on a tag it *fails* if all four secrets are set and the APK
still came out debug-signed.

Two more layers stop a debug-signed APK reaching a Release: the android job
fails when 1-3 of the 4 secrets are set (a partial set silently debug-signs),
and on tags CI exports `ANDROID_REQUIRE_RELEASE_SIGNING=true`, which makes
`android/app/build.gradle.kts` throw instead of falling back. Locally the
variable is unset, so `flutter build apk --release` still gives you a runnable
debug-signed APK for testing.

## 3. iOS and macOS / TestFlight

iPadOS cannot be sideloaded from GitHub, so the iPhone, iPad and Mac apps are
distributed through TestFlight and then the App Store, never as GitHub assets.

1. **Apple Developer Program**: enroll Wyss Center as an **organization**
   (needs a **D-U-N-S number**); apply for the **nonprofit fee waiver** ($0).
   This includes code-signing certificates + TestFlight + App Store.
2. **Agreements**: the Account Holder accepts every pending agreement on
   developer.apple.com and in App Store Connect. Apple refuses uploads while
   one is waiting, and new versions appear from time to time, so check there
   first when a tag's upload is refused.
3. **App Store Connect team key**: the Account Holder creates it under *App
   Store Connect > Users and Access > Integrations > App Store Connect API >
   Team Keys*. The key has the Developer role and only uploads; it does not
   sign. Do not revoke it: every upload depends on it. The `.p8` file
   downloads once and Apple cannot issue it again, so keep it in the team's
   password manager. The key gives three secrets of the `release` environment
   (see the Admin section below): `APP_STORE_CONNECT_KEY_ID` (the key's ID),
   `APP_STORE_CONNECT_ISSUER_ID` (shown above the list of team keys) and
   `APP_STORE_CONNECT_API_KEY` (the contents of the `.p8`).
4. **Signing certificates and profiles**: the IT team keeps an Apple
   Distribution certificate, which signs both apps, a Mac Installer
   Distribution certificate, which signs the macOS installer package, and two
   App Store provisioning profiles for `ch.wysscenter.dbsAnnotator`, named
   "DBS Annotator iOS App Store" and "DBS Annotator macOS App Store". They are
   six more secrets of the `release` environment: `APPLE_DIST_P12_BASE64` and
   `APPLE_INSTALLER_P12_BASE64` (the two certificates as base64 `.p12`
   files), `APPLE_P12_PASSWORD` (the password of both `.p12` files),
   `APPLE_IOS_PROFILE_BASE64` (the iOS `.mobileprovision`, base64),
   `APPLE_MACOS_PROFILE_BASE64` (the macOS `.provisionprofile`, base64) and
   `APPLE_KEYCHAIN_PASSWORD` (any password, for a temporary keychain on the
   runner).

That is the whole setup. There are no registered devices and no fastlane, but
the certificates and profiles expire on 3 December 2027 and have to be renewed
(below).

The `ios` and `macos` jobs archive the app on every run, ad hoc signed, with no
secrets and no contact with Apple. Ad hoc signing keeps the app's entitlements,
so the `macos` job then checks that the archived app has
`com.apple.security.app-sandbox` and fails if it does not: the Mac App Store
requires the sandbox, and Save As depends on the entitlements in
`macos/Runner/Release.entitlements`. A lost sandbox therefore shows on the pull
request, not first on a tag. On a `v*` tag with the key configured, each job
installs the certificates and its platform's profile in a temporary keychain,
then runs `xcodebuild -exportArchive` with `.github/ExportOptions-ios.plist` or
`.github/ExportOptions-macos.plist`. Both sign manually, naming the certificate
and the profile, and the export uploads the result to App Store Connect with
the key. The run summary names the version and build number uploaded, and a
last step deletes the keychain, even when the upload fails. Without the key,
both jobs warn in the run summary that nothing was shipped and stay green.

`CFBundleShortVersionString` allows no pre-release stage, so CI passes only
`X.Y.Z` as `--build-name` on both platforms: `0.8.0-rc.1` uploads as `0.8.0`.
Left to itself, Flutter would turn it into `0.8.0.1`, which App Store Connect
rejects and which sorts after the final `0.8.0`. The build number is the
pubspec's `+N`, unchanged: `manageAppVersionAndBuildNumber` is false in both
ExportOptions files, and App Store Connect refuses a build whose number is not
higher than the last one uploaded for that version. A job that has already
uploaded therefore fails when it runs again. If one of the two jobs fails after
the other has uploaded, use *Re-run failed jobs*, never *Re-run all jobs*.

The IT team renews the certificates and profiles before 3 December 2027. A
profile accepts only the certificate it was made with, so whenever the Apple
Distribution certificate is renewed, both profiles are regenerated with it.
Then, on a Mac, replace the secret of each file that changed, and
`APPLE_P12_PASSWORD` too if the new `.p12` files have a different password:

```bash
base64 -i distribution.p12 | gh secret set APPLE_DIST_P12_BASE64 --env release
base64 -i installer.p12 | gh secret set APPLE_INSTALLER_P12_BASE64 --env release
base64 -i ios.mobileprovision | gh secret set APPLE_IOS_PROFILE_BASE64 --env release
base64 -i macos.provisionprofile | gh secret set APPLE_MACOS_PROFILE_BASE64 --env release
gh secret set APPLE_P12_PASSWORD --env release
```

When a tag's ios or macos job fails, the step tells you where to look:

- *Install the signing identity*: an `APPLE_*` secret is missing or wrong,
  such as a `.p12` that does not match `APPLE_P12_PASSWORD`, or a profile that
  is not valid base64.
- *Upload to TestFlight*, with a signing error during the export: a
  certificate or profile has expired, or a profile was not regenerated with the
  current certificate. Renew as above.
- *Upload to TestFlight*, refused after signing: a pending agreement (step 2)
  or a build number already uploaded (above).

## 4. Windows / Microsoft Store (MSIX)

**No code-signing certificate is needed, and none should be bought.** Microsoft
re-signs MSIX packages themselves after certification: *"You don't need to
purchase a CA-trusted code signing certificate for MSIX/AppX Store
submissions"*, and *"USB tokens or hardware security modules (HSMs) are not
required."* This holds only for MSIX: an MSI or EXE submission is **not**
re-signed and would have to be Authenticode-signed by you, which is one more
reason MSIX is the format here. Partner Center registration is also free now, for
both individual and company accounts, so there is no fee waiver to apply for.

(Microsoft **Trusted Signing**, the cheap way to sign *outside* the Store, is
almost certainly unavailable to this project: public-trust identity validation
requires a legal entity in the USA, Canada, the EU or the UK with three or more
years of verifiable history. The Wyss Center is a Swiss foundation. Don't budget
for it without checking eligibility first.)

### Build it

```bash
flutter build windows --release      # build first
dart run msix:build                  # then package
cp windows/msix/BadgeLogo.*.png build/windows/x64/runner/Release/Images/
dart run msix:pack
```

The `cp` is there because the msix package renders every tile, the lock-screen
badge included, from the full-colour `logo_path`, and a badge must be white on
transparency. The certification kit rejects the generated one. The white
badges in `windows/msix/` come from `tool/build_brand_assets.py`, and copying
them between `msix:build` and `msix:pack` keeps the names that `resources.pri`
already indexes. Any options, such as `--store` and the identity flags, go to
both `msix:build` and `msix:pack`.

That order is not optional. `msix_config` sets `build_windows: false` because
letting the packaging step launch its own `flutter build windows` has twice
caused Flutter's build system to delete
`windows/flutter/ephemeral/cpp_client_wrapper/*.cc` and then skip re-copying
them, so the *next* build fails with `C1083: Cannot open source file` on files
nobody touched. If you ever hit that, `flutter clean` fixes it.

The output is `build/windows/msix/dbs_annotator.msix`.

### The signing certificate (sideload builds only)

**Do not distribute a package signed with the default certificate.** With no
`certificate_path` configured, the tool signs with a `test_certificate.pfx` that
ships *inside the msix pub package*, with subject `CN=Msix Testing, O=Msix
Testing Corporation`, so its private key is public and anyone can sign anything
with it. Asking someone to trust that certificate asks them to trust every
package signed with it, forever. It is fine for "does my package install at
all" on your own machine and nothing more.

For anything you hand to another person, make your own:

```powershell
# Subject must match the `publisher` you set in msix_config, exactly.
$c = New-SelfSignedCertificate -Type Custom -Subject "CN=Wyss Center for Bio and Neuroengineering" `
  -KeyUsage DigitalSignature -FriendlyName "DBS Annotator sideload" `
  -CertStoreLocation "Cert:\CurrentUser\My" `
  -TextExtension @("2.5.29.37={text}1.3.6.1.5.5.7.3.3", "2.5.29.19={text}")
$p = ConvertTo-SecureString -String "<password>" -Force -AsPlainText
Export-PfxCertificate -cert "Cert:\CurrentUser\My\$($c.Thumbprint)" -FilePath signing.pfx -Password $p
```

Then set `certificate_path`/`certificate_password` (or pass
`--certificate-path`/`--certificate-password`) and add `publisher: CN=Wyss Center
for Bio and Neuroengineering` to `msix_config`. The manifest `Publisher` must
match the certificate subject character for character or Windows rejects the
package. Keep the `.pfx` out of git; `*.pfx`/`*.cer`/`*.p12` are gitignored. In
CI, store it base64-encoded as the `WINDOWS_CERT_BASE64` secret with
`WINDOWS_CERT_PASSWORD`; the windows job decodes it, signs, and shreds it
afterwards even if the build fails.

Note there is **no separate `.cer` file** to distribute: the certificate travels
inside the signed `.msix`, and recipients trust it from the file's *Properties >
Digital Signatures* tab. The documentation's Installation page has that procedure
and the warning that goes with it.

None of this applies to the Store: Microsoft re-signs, so a Store build is
produced unsigned with `--store` and needs no certificate at all.
### What to do in Partner Center

Steps 1 and 2 are what unblock the Store identity, so they gate everything else.

1. **Reserve the app name**: *Apps and games > New product > App*. Pick the final
   name here; the reservation is what `identity_name` is derived from.
2. **Copy the identity values**: *Product management > View app identity
   details*, which gives `Package/Identity/Name`, `Publisher` (the `CN=…` string)
   and `Publisher display name`. These are **case-sensitive, punctuation
   included**. Microsoft's own warning is that *"Spaces and other punctuation
   must also match"*, and a mismatch is the most common submission rejection.
   They are **not committed**. Set them as GitHub repository *variables*, not
   secrets, because they are public identifiers:
   `MSIX_IDENTITY_NAME`, `MSIX_PUBLISHER`, `MSIX_PUBLISHER_DISPLAY_NAME`.
   For a local Store build, pass them on the command line instead:

   ```bash
   args=(--store
     --identity-name "<Package/Identity/Name>"
     --publisher "<CN=...>"
     --publisher-display-name "<Publisher display name>")
   dart run msix:build "${args[@]}"
   cp windows/msix/BadgeLogo.*.png build/windows/x64/runner/Release/Images/
   dart run msix:pack "${args[@]}"
   ```

   `--store` produces an **unsigned** package, which is correct, because
   Microsoft signs it. It fails loudly if any of the three is missing rather
   than quietly emitting a self-signed one.
3. **Business verification**: must complete before anything publishes. It is
   independent of the code and can take days; start it early.
4. **Age rating**: the IARC questionnaire. Required for every submission.
5. **Privacy policy URL**: the docs carry the statement on the *Privacy* page,
   `docs/privacy.rst`. Point the submission at its published URL.
6. **Set the audience to private** while evaluating, under *Pricing and
   availability > Audience > Private audience*, listing tester email addresses.
   The listing is then not publicly discoverable. A **package flight** is the
   alternative when you want a separate tester build stream alongside a public
   listing.
7. **Run the Windows App Certification Kit** against the package before
   uploading. It catches most certification failures locally, without spending a
   review cycle. From an administrator PowerShell:

   ```powershell
   $wack = "C:\Program Files (x86)\Windows Kits\10\App Certification Kit\appcert.exe"
   & $wack reset
   & $wack test -appxpackagepath "$PWD\build\windows\msix\dbs_annotator.msix" -reportoutputpath "$HOME\wack.xml"
   ```

   The report should say `OVERALL_RESULT=PASS`. Two optional tests fail on every
   Flutter app and need no action: *Archive files usage* flags
   `flutter_assets\NOTICES.Z`, the compressed licence text, and *Blocked
   executables* flags process-launch references in the Flutter engine and in
   `url_launcher`.

### Versioning

MSIX needs four components and Microsoft reserves the fourth: *"the last (fourth)
section of the version number is reserved for Store use and must be left as 0"*.
`msix_version` in `pubspec.yaml` is therefore `<major.minor.patch>.0` of the
pubspec version, enforced by `test/version_parity_test.dart`; a pre-release
stage has no place in it. On a tag, CI requires the tag to equal the pubspec
version and checks the built package against `msix_version`.

One caveat to expect: the same Microsoft page says the first section *"cannot be
0"*. That sentence sits in a section about UWP packages and it is not established
that Partner Center enforces it for a packaged desktop app. If a `0.x` package
is rejected at upload, that is why, and the fix is a major-version bump.
Package validation runs before review, so finding out costs nothing.

## 5. Cut a release

`tool/release.dart` walks through it and asks before every step that changes a
file, commits, pushes or tags. Start from a clean, up-to-date `main`:

```bash
dart run tool/release.dart            # or name the version: dart run tool/release.dart 0.7.0-rc.1
```

It offers the next versions, previews the release notes from `newsfragments/`,
writes the version to `pubspec.yaml` (raising the `+N` build number by one),
`msix_version`, `lib/app_info.dart` and `CITATION.cff`, runs the version parity
test and, if you want, the analyzer and full test suite, then commits to a
`release/vX.Y.Z` branch and opens a pull request labelled `skip-changelog`.
Once that is merged:

```bash
dart run tool/release.dart tag
```

tags the merge commit `vX.Y.Z` and pushes the tag, which starts the build below.
If `main` has moved on since the merge, it refuses and prints the `git tag`
command to tag the release commit by hand.

A final release also runs `uvx towncrier@26.9.0 build`, which moves every fragment into
`CHANGELOG.md` under the new version and deletes the files. That section is
also the text for the GitHub Release notes and for the Microsoft Store's
*What's new*. Check it reads well for a clinician before merging: it is what
they will see.

### Pre-releases

A version with a stage, `X.Y.Z-alpha.N`, `X.Y.Z-beta.N` or `X.Y.Z-rc.N`, is a
pre-release. It goes through the same two steps and every CI job, and its draft
is marked as a GitHub *prerelease*: never `latest`. Differences from a final
release:

- `CHANGELOG.md` is not touched and the fragments stay, so the final release's
  section lists everything since the previous final release.
- The version, stage included, reaches the reports, the BIDS metadata and the
  Android `versionName`. The `+N` build number still rises with every
  pre-release, as Google Play requires.
- iOS and macOS get only `X.Y.Z`, because `CFBundleShortVersionString` allows
  no stage; CI passes it as `--build-name` (section 3).
- The MSIX is `X.Y.Z.0`, the same as the final release, because MSIX has no
  room for a stage. Do not submit a pre-release MSIX to the Store, or the final
  release cannot reuse its version.
- A sideloaded pre-release MSIX must be uninstalled before the final MSIX of
  the same version is installed. Uninstalling deletes the app's data, including
  an unfinished session's working copy, so export unfinished sessions first.

Stages sort `alpha` < `beta` < `rc` < final. The script accepts only versions
newer than the latest tag and not older than the version already in
`pubspec.yaml`.

**CI publishes a draft, never a live release.** The tag runs static checks (which
assert the tag matches `pubspec.yaml` before anything is built), the tests, and
all five platform builds; each produces one named archive. A single `release`
job then downloads them, checks a **manifest** of expected assets, and creates
one draft. If any job fails, that job never runs, so no Release object is
created at all and there is nothing to retract.

You then read the asset list and click **Publish**. That is the whole point: the
automation guarantees "every gate passed and nothing is missing"; the decision
to publish is yours.

To rehearse a release, cut an `-rc.N` pre-release: it builds exactly what the
final release will, and its draft can be deleted unpublished.

What is and is not in a release:

| Platform | Asset |
|---|---|
| Linux | `.tar.gz` of the bundle (`tar`, because artifact uploads drop the executable bit) |
| Windows | portable `.zip`, plus an `.msix` **only** when `MSIX_IDENTITY_NAME` or `WINDOWS_CERT_BASE64` is configured (otherwise the step is skipped, the job stays green, and the run summary says why) |
| Android | signed `.apk` and `.aab` |
| macOS, iOS | **nothing**: both go to TestFlight on tags when the App Store Connect key and the `APPLE_*` signing secrets are configured (section 3) |

TestFlight upload requires the App Store Connect secrets; without them the ios
and macos jobs archive the app, warn in the run summary that nothing was
shipped, and stay green.
Link the TestFlight invite from the Release notes once it exists.

## Admin: put the signing secrets behind an environment

Needs repository admin; maintain access is not enough. The jobs in `ci.yml` that read
signing or store secrets (windows, macos, android, ios, release) already declare an
environment: `release` on `v*` tags and `build` everywhere else. Until the secrets are
moved, behaviour is unchanged: they stay readable as repository secrets.

1. Settings > Environments > New environment, name it `build`. Leave it empty, with no
   secrets and no protection rules; do not rely on GitHub creating it on first use, since
   that is not confirmed for Dependabot or fork pull request runs.
2. Settings > Environments > New environment, name it `release`.
3. Under Deployment branches and tags choose Selected branches and tags, then Add
   deployment branch or tag rule, type Tag, pattern `v*`.
4. Optional: tick Required reviewers and add the people who must approve each release.
   GitHub approves deployments per environment for a run, and the jobs waiting at
   the same time are approved together. A tag run asks twice: once for the windows,
   macos, android and ios build jobs, and once, after they finish, for the release
   job, which needs all four.
5. Under Environment secrets add each of these with its current value:
   `WINDOWS_CERT_BASE64`, `WINDOWS_CERT_PASSWORD`, `ANDROID_KEYSTORE_BASE64`,
   `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`, `ANDROID_STORE_PASSWORD`,
   `APP_STORE_CONNECT_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID`,
   `APP_STORE_CONNECT_API_KEY`.
6. Settings > Secrets and variables > Actions: delete the repository copy of each of
   the nine secrets. Until then a branch run could still read them.

## Scale-up later (same artifacts, no rebuild)

The `.aab` goes to a Google Play track, the TestFlight build to the App Store,
and the `.ipa`/`.aab` to MDM (Apple Business Manager, Android Enterprise).
