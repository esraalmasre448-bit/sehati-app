# صحتي — Flutter Android/iOS client foundation

This is an isolated migration branch. It is not merged into the Kotlin Android production baseline and is not a release build.

## Implemented in this branch
- Arabic-first RTL Material 3 client.
- API authentication and secure access-token storage.
- PostgreSQL API integration for doctor directory, patient health profile, family members, medication plans, appointments, doctor appointment management, and prescription viewing.
- Firebase SDK dependencies removed from this Flutter client; the legacy Kotlin application and Firebase project remain untouched.
- API URL is injected at build time through `SEHATI_API_BASE_URL`.

## Local checks

From this directory:

```sh
flutter pub get
flutter analyze
flutter test
```

For a local Android emulator development server:

```sh
flutter run --dart-define=SEHATI_API_BASE_URL=http://10.0.2.2:8080
```

For a release build, use an HTTPS endpoint:

```sh
flutter build apk --release --dart-define=SEHATI_API_BASE_URL=https://YOUR_API_HOST
```

Do not put database credentials, JWT secrets, or signing keys in Flutter build arguments.

## Still incomplete — do not ship
- Messaging, notifications/push, file uploads, visit summaries, complete doctor onboarding and branch management.
- Password reset and email verification provider integration; password reset currently returns a clear not-configured response.
- Refresh-token rotation and session revocation.
- Full admin UI, payment workflows, and subscription management UI.
- Complete feature parity with the original Kotlin application.
- PostgreSQL integration tests, security review, migration/import validation, and end-to-end testing.
- Android signing/release validation and iOS runner/signing on macOS with an Apple Developer account.

The legacy Kotlin Android app and its Firebase configuration remain intact. Do not merge this branch or remove legacy services until parity, data migration, and release checks pass.
