# Engineering Lessons — طريق صحتي

This file records verified project-specific safeguards. It is preventive guidance unless a dated audit entry explicitly records an incident.

## Migration and parity
- Treat Kotlin on `main` as the Android behavior reference and `flutter_app/` as the shared Android/iOS target.
- A matching screen or route name is not feature parity. Verify complete user flows, persistence, authorization, error states, lifecycle, offline behavior and platform permissions.
- Keep Kotlin source, package identity, Firebase configuration and deployed services intact until the Flutter cutover is explicitly approved.
- Keep `MIGRATION_AUDIT.md` and `docs/FLUTTER_PARITY_MATRIX.md` aligned with current source and dated CI evidence. Historical snapshots must be labelled historical.

## Verification
- Run Flutter checks from `flutter_app/`: `flutter pub get`, `flutter analyze`, and `flutter test`.
- Use `.github/workflows/flutter-android-check.yml` for analyzer, tests, generated Android manifest validation and Java/Kotlin compilation. A source compile is not an APK build.
- Use `.github/workflows/admin-migration-check.yml` for PostgreSQL 16 migrations, API syntax and HTTP integration checks.
- Record exact commit SHA and workflow run URL. Never claim a device test, signed release, storage operation or production deployment from CI source checks alone.
- Validate every workflow YAML file with a real YAML parser. Keep `run:` block indentation valid; do not infer YAML validity from visual inspection.
- For PostgreSQL integration tests using positional parameters, use `PREPARE` / `EXECUTE` when validating SQL statements outside the application query wrapper.

## Android compatibility and safety
- Preserve `applicationId=com.sehati.app` and the existing signing identity. Never generate or substitute a keystore to make a build pass.
- Do not expose or print `KS_PASS`, `KEYSTORE_B64`, `SEHATI_API_BASE_URL`, or any other credential.
- Keep `versionCode` monotonic for release builds and verify installation over the existing app before claiming upgrade compatibility.
- Do not weaken authorization rules, skip checks, disable tests, force-push, or delete production data to get a green run.
- Do not deploy server changes or paid services without the required owner approval.

## Health-data and offline behavior
- Medical files remain private unless the patient explicitly grants time-limited, revocable sharing. Re-check authorization at every read/download.
- Medication alarms must be scheduled locally on-device and remain able to fire offline; server synchronization is separate from local alarm delivery.
- Treat camera, storage, notification, exact-alarm, location and biometric behavior as requiring physical-device validation in addition to CI.

## CI dependency pinning
- Pin the Firebase CLI used by Firestore emulator workflows to a verified published version. A floating `firebase-tools@14` install resolved an `eventsource-parser@3.1.2` tarball that the npm registry returned as 404; `firebase-tools@14.21.0` resolves the published `eventsource-parser@3.1.1` dependency set.
- When CI fails during dependency installation, inspect the exact tarball URL and package version before changing application code. Do not weaken or skip the security test.

- For account-scoped first-run UI, key the gate by authenticated user ID and key test app roots when switching accounts; otherwise Flutter can retain the same Navigator/home state and make a new-account test appear to reuse the old account's widget.


## Patient dashboard parity and responsive layout
- Build featured specialty shortcuts from the canonical Flutter specialty catalogue, and pass the selected specialty into the existing directory rather than duplicating or restyling the directory screen.
- Populate doctor cards only from the authenticated approved-doctor API. The API returns the stable `uid`, name, specialty, city and branch coordinates; do not invent ratings or substitute placeholder doctor records.
- For dashboard sections that contain a title and a secondary action, use a wrapping layout instead of a fixed horizontal `Row` when Arabic text scaling can reduce available width. Verify at 360px with 1.3 text scaling.
- Test lazily built children by scrolling the outer dashboard list until each target becomes visible; do not assume off-screen GridView children already exist in the widget tree.

- For dashboard search parity, pass the submitted query into the existing doctor-directory page as an explicit initial value; keep the API query path centralized in `SehatiData.doctors()` and test that the query survives navigation. Do not duplicate the directory or alter the specialty-directory design for a home-only search feature.
- For nearby doctor ordering on a patient home screen, keep location opt-in: do not request permission during dashboard load. Sort only records with valid coordinates by computed distance, retain records without coordinates after them, and display no distance for missing coordinates. Test sorting and prove no location callback occurs before the explicit user tap.

- Nearby sorting must use the primary branch coordinates returned by the doctors API, not guessed profile fields. Keep doctors without coordinates visible, do not invent a distance, and ask for location only after an explicit user action. A clinic-directions shortcut must lead through a real doctor/branch selection flow to the existing map launcher rather than merely opening the generic directory.

- Audit destination behavior, not just labels: the services-hub item promised clinic directions but originally opened only the generic doctor directory. Connect the label to the complete doctor → branch → map flow and add a navigation regression test.


## Navigation regression tests
- A passing widget test can still hide a missed tap when Flutter reports a hit-test warning. For scrollable home shortcuts, scroll the actual `ListTile` into view, call `ensureVisible`, tap the tile, and assert a destination-specific `AppBar` rather than a generic label that may already exist in the underlying navigation shell.
- Keep home-action route coverage separate from feature parity: a route to an implemented page does not prove its complete persistence, authorization, lifecycle, offline, or device behavior.


## Doctor profile image data
- When preserving the legacy inline doctor photo field in the PostgreSQL-backed app, keep the payload bounded and validate both base64 syntax and JPEG/PNG/WebP signatures server-side before merging into `profile_data`. Return the field only through the authenticated doctor profile and the intended public doctor directory; never accept arbitrary URLs or unbounded image strings.

- Treat a legacy base64 doctor photo as image bytes, not a URL. Validate the image signature and decoded-size limit at the API boundary, and use one shared avatar widget with safe fallback across every patient-facing doctor card. Keep the photo field out of unrelated endpoints and preserve the API's approved-doctor filtering.


## Android workplace geofencing
- Background workplace detection must use Play Services geofences and a manifest receiver; a foreground location stream cannot provide reliable enter/exit events after the process is suspended.
- Register only after the user has accepted the in-app explanation and Android reports `LocationPermission.always`. A manifest declaration alone is not consent; keep the explicit route to app settings and allow the user to decline.
- Persist only workplace IDs/coordinates and encrypted API credentials. Use Android Keystore AES-GCM for the limited background session; never store raw access/refresh tokens in plain SharedPreferences.
- The receiver sends only `AT_WORK`/ `OFFSITE` plus an owned workplace ID, never raw coordinates or route history. Refresh-token rotation in the native worker must be synchronized with Flutter's API client.
- Track overlapping active geofences as a set so exiting one workplace does not incorrectly mark a doctor OFFSITE while still inside another.
- Restore registrations after boot/package replacement, remove registrations and encrypted credentials on logout, and test permission revocation, token rotation, reboot and OEM battery restrictions on real devices.
- CI compilation/contract checks do not prove Play Services delivery or Android background permission behavior on a physical device.

- Android Play Services geofencing requires precise fine-location access in addition to the Always/background grant; coarse-only permission must fail closed rather than silently claim background detection is active.
- When replacing geofence registrations or restoring after reboot, reset the locally tracked active set and send OFFSITE before registering the initial ENTER trigger. Otherwise a stale AT_WORK state can survive a reboot or a changed workplace configuration.
- A user may decline the OS permission after accepting the app explanation. Preserve the app-level choice so granting Always later can activate geofences on the next resume; only an explicit in-app decline/logout should revoke that choice.

## Android release manifest generation incident — 2026-12-27
- Failure: `Sehati signed Android release`, step `Generate Android runner with production package ID`, run [52033281674](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/52033281674).
- Root cause: manifest insertion was guarded only by the presence of `ScheduledNotificationReceiver`. When Flutter/plugin-generated manifest already contained that one receiver, the workflow skipped the entire receiver block, leaving app medication receivers/audio service and related manifest declarations absent; the required-entry validation then stopped the release.
- Fix: add each required permission and Android component independently by its fully-qualified `android:name`, preserving existing declarations while adding only missing ones. Include the background-location permission required by the Always-location workflow.
- Preventive rule: never use one component as a proxy for a group of manifest declarations. Make manifest generation idempotent per permission/component and validate every required entry after insertion; keep the release manifest contract aligned with the Android check workflow.

## Android signed release Tink dependency conflict — 2026-12-27
- Failure: release run [52101421641](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/52101421641) passed runner generation, Android setup, dependency installation, analysis and tests, then failed at `:app:checkReleaseDuplicateClasses` because `com.google.crypto.tink:tink:1.24.0` and `com.google.crypto.tink:tink-android:1.9.0` both supplied `com.google.crypto.tink.*` classes.
- Root cause: UnifiedPush documents this exact duplicate-class case when another Android dependency also includes Tink. Keep one Android Tink artifact across the dependency graph.
- Fix: generated Android app Gradle configuration substitutes `com.google.crypto.tink:tink` with `com.google.crypto.tink:tink-android:1.24.0` and forces that artifact for all configurations.
- Release safety: compare the decoded production keystore certificate SHA-256 against the approved upgrade fingerprint before building. Never publish an APK signed with a different certificate; restore the approved keystore secret rather than rotating or replacing the key.

## Registration email verification
- Do not issue an access or refresh token before the email verification code is confirmed.
- Store only a cryptographic hash of the six-digit code; enforce expiry, attempt limits, resend cooldown and daily send limits.
- Keep verification-code disclosure strictly inside isolated CI test mode. Never return verification codes in production responses.
- Preserve verified status for accounts that existed before enforcement; new accounts remain unverified until confirmation.
- Test the unverified-login denial, successful verification, and refresh-token rotation after verification.

## Android specialty header image crash — 2026-12-28
- Device report: `java.lang.NullPointerException: null cannot be cast to non-null type android.graphics.drawable.BitmapDrawable`; Compose image-resource loading failed from `SpecialtyHeroArt` while entering `AllSpecialtiesScreen`. The captured resource label was `res/ui.jpg`.
- The inspected source at APK 753 commit `0984722acaaf7873d424aad53acfa42403e52571` referenced `R.drawable.sehati_specialties_hero`, and that JPEG exists in `app/src/main/res/drawable-nodpi/`; repository search did not find a source reference to `ui.jpg`. Therefore the exact origin of that resource label is not yet proven.
- Defensive fix on branch `fix/android-specialty-hero-resource-crash`: switch the specialty header artwork to a bundled Android vector drawable (`R.drawable.specialties_hero`) so Compose does not need to decode a bitmap or cast a drawable to `BitmapDrawable` on this screen. The existing JPEG is retained and specialty tile artwork/layout are untouched.
- Preventive rule: for critical Compose header artwork, prefer a bundled vector drawable when bitmap-resource decoding can crash screen composition; verify the exact packaged resource and reproduce the screen on a device before closing a crash report.
- Verification boundary: source edits alone do not prove the crash is fixed. Require Android compile/build, inspection of the built APK resource table, and a real-device tap-through of “عرض كل التخصصات”.


## Android signed release Lint runtime incompatibility — 2026-12-28
- Failure: signed release run [52193036677](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/52193036677) passed keystore restore/password/fingerprint validation, then failed at `:image_picker_android:lintVitalAnalyzeRelease`.
- Root cause indicated by the captured detector crash: Android Lint's Java parser invoked `java.util.List.removeLast()`, which is unavailable on Java 17. The failure is a Lint/runtime JDK API mismatch, not an application source diagnostic or signing-key failure.
- Corrective change: run the generated Android release build and Lint under Temurin JDK 21; retain Lint and all release/signature checks enabled.
- Verification boundary: require the PR CI checks, then a signed release run to pass `lintVitalAnalyzeRelease`, APK signing-certificate verification and artifact upload before calling the release fixed. Do not claim a signed APK until that run completes.
