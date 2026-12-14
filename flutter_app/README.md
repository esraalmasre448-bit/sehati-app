# صحتي — Flutter foundation

This directory is an isolated Flutter application foundation for the planned shared Android/iOS client.

## Current status

- Arabic-first RTL Material 3 starter screen.
- Shared Flutter package and widget test.
- No Firebase SDK initialization or credentials are included yet.
- No authentication, patient records, booking, messaging, reminders, or production API calls are connected.
- Existing Kotlin Android app, Firebase backend, Firestore rules, Cloudflare worker, and current releases remain unchanged.

## Local / cloud setup

Install Flutter stable, then from this directory run:

```sh
flutter pub get
flutter analyze
flutter test
```

Generate platform runner folders when needed:

```sh
flutter create --platforms=android,ios --org com.sehati .
```

An iOS build must run on macOS with Xcode. App Store distribution additionally requires Apple Developer enrollment and signing setup. A simulator/device build is not yet a release-ready app.

## Next migration stages

1. Reconcile all current Kotlin screens and workflows into a feature parity checklist.
2. Port authentication and user roles.
3. Integrate Firebase using platform-specific configuration supplied securely by the project owner.
4. Port patient/doctor profiles, specialties, appointments, queues, prescriptions, chat, notifications, and account features.
5. Implement and test iOS equivalents for Android-only background location, medication reminders, biometrics, and push behavior.
6. Run privacy/security review and end-to-end tests before any store release.
