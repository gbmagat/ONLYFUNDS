# Development and validation

Start with [setup](docs/SETUP.md) and a separate Firebase project with synthetic data.

## Local checks

```sh
flutter pub get
flutter analyze
flutter test
git diff --check
```

[CI](#continuous-integration) runs the first three on every push and pull request. The tests in `test/` cover amount validation, the shared widgets, the report calculations (including the monthly forecast and alerts), and the transaction and savings services. The service tests run against a fake Firestore (`fake_cloud_firestore`, whose transactions `test/support/fake_firestore.dart` makes behave like Firestore's) and a fake signed-in user, so they need no Firebase project. The pages, sign-in, and the account and analytics services are not tested yet, and a fake cannot show how concurrent writes behave, so a passing CI run says nothing about those.

For changes to records or totals, follow [the demo walkthrough](docs/DEMO.md). Also check empty accounts, invalid amounts, insufficient balance, sign-out/sign-in, multiple users, and a new month.

### Firestore rules tests

`firestore-tests/` checks `firestore.rules` against the local Firestore emulator. It needs Node.js 24.12 or later and Java 21 or later, but not Flutter or a Firebase account. From the repository root:

```sh
cd firestore-tests
npm ci
npm test
```

The first run downloads the Firestore emulator (about 140 MB) into `~/.cache/firebase/emulators`. The tests use the offline demo project `demo-onlyfunds`, so they never read or change a real Firebase project. They check that each signed-in user can read and write only their own `users/{uid}` tree, and that other users, signed-out visitors, and paths outside `users/` are denied. Run them after every change to `firestore.rules`, and add a test when the app starts writing to a new path.

## Continuous integration

`.github/workflows/ci.yml` runs on every push to `main`, on every pull request, and on demand from the repository's **Actions** tab. It has three jobs:

- **Flutter analyze and test** installs Flutter 3.35.1, the release recorded in `.metadata`. It runs `flutter pub get`, checks that `pubspec.lock` did not change, then runs `flutter analyze` and `flutter test`.
- **Firestore rules tests** runs `npm ci` and `npm test` in `firestore-tests/` with Node.js 24 and Java 21.
- **Android build** runs `flutter build apk --release` with Flutter 3.35.1 and JDK 17 and keeps the APK for 14 days. Without `android/key.properties`, the APK is signed with the debug key: it installs on a phone for testing but cannot be published to Google Play. To download it, sign in to GitHub, open a run in the **Actions** tab, and select `app-release.apk` under **Artifacts**. It connects to the Firebase project in `lib/firebase_options.dart`.

Analyzer findings, failing Flutter and rules tests, an out-of-date `pubspec.lock`, and Android build errors show up as annotations on the commit or pull request, each pointing at the line involved, so you rarely need the job log. If `flutter pub get` or `npm ci` itself fails, the annotation only reports the exit code; the reason is in the job log, which needs a GitHub sign-in. GitHub keeps at most 10 annotations of each severity per step, so when `flutter analyze` fails, one more annotation gives its total issue count. `flutter analyze` fails on info-level lints as well as warnings and errors. If the lockfile check fails, run `flutter pub get` with Flutter 3.35.1 and commit `pubspec.lock`; the annotation shows what pub changed. When the project moves to a newer Flutter release, update `flutter-version` in the workflow.

## Useful next contributions

- Test concurrent submissions and failure handling for transactions, deposits, and goals against the Firestore emulator.
- Verify in an emulator that account deletion removes nested records when monthly parent documents do not exist.
- Add widget and integration tests for the budgeting pages, and service tests for sign-in and account deletion.
- Evaluate the monthly-total regression against a baseline with held-out error metrics, and test it with seeded multi-month data.
- Persist notification settings/history and clarify sample alerts in the UI.
- Add real screenshots and verified platform/build instructions.

Keep documentation synchronized with behavior. Include purpose, validation, and remaining limitations in pull requests. Never commit real financial records, passwords, CLI tokens, or service-account credentials.
