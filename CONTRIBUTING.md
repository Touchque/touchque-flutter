# Contributing

Thanks for considering a contribution to `touchque_flutter`.

## Setup

Flutter 3.44 or later:

```bash
flutter pub get
(cd example && flutter pub get)
```

## Running tests

```bash
dart format --output=none --set-exit-if-changed .
flutter analyze lib test
(cd example && flutter analyze)
flutter test --test-randomize-ordering-seed random
flutter pub publish --dry-run
```

`flutter test` checks the Dart layer against mocked platform channels. The
native work behind the channels is tested in the native SDKs,
[touchque-ios](https://github.com/Touchque/touchque-ios) and
[touchque-android](https://github.com/Touchque/touchque-android).

To build the example app, see
[example/README.md](https://github.com/Touchque/touchque-flutter/blob/main/example/README.md):

```bash
cd example
flutter build apk --debug
flutter build ios --simulator --debug
```

## Working on the native SDKs

By default the plugin uses the released native SDKs: touchque-ios from GitHub
through Swift Package Manager (or the Touchque pod), and
`com.touchque:touchque-android` from Maven Central. To build the example
against local clones instead:

- **iOS, Swift Package Manager:** point `TOUCHQUE_IOS_PATH` at your clone of
  touchque-ios. The folder must be named `touchque-ios`.

  ```bash
  cd example
  TOUCHQUE_IOS_PATH=/absolute/path/to/touchque-ios flutter run
  ```

- **iOS, CocoaPods:** put `pod 'Touchque', :path => '/absolute/path/to/touchque-ios'`
  in `example/ios/Podfile` instead of the `:git` line.
- **Android:** publish your clone of touchque-android to Maven local, then let
  the example use it:

  ```bash
  ./gradlew :touchque:publishToMavenLocal      # in touchque-android
  cd example
  TOUCHQUE_ANDROID_MAVEN_LOCAL=true flutter run
  ```

  The local build has the released version number, so publish it again after
  every native change.

## Making a change

1. Add tests. A behaviour change without a test won't be merged.
2. Update `CHANGELOG.md` (Keep a Changelog format) under the top `## [X.Y.Z] — Unreleased` heading.
3. Keep code, comments, docs and error messages in English.
4. Keep `dart format` and `flutter analyze` clean.

## Releasing

Touchque maintainers publish releases to pub.dev; pushing a tag publishes
nothing by itself. The plugin is released together with the native SDKs, after
them, and each plugin release names the native releases it was built and tested
with:

- Android: an exact version, `com.touchque:touchque-android:X.Y.Z` in
  `android/build.gradle.kts`.
- iOS: up to the next minor version, `.upToNextMinor(from: "X.Y.Z")` in
  `ios/touchque_flutter/Package.swift` and `'~> X.Y.Z'` in
  `ios/touchque_flutter.podspec`; the README's Podfile line names the
  touchque-ios tag.

A release sets the same version in `pubspec.yaml`, `ios/touchque_flutter.podspec`
and `android/build.gradle.kts`, dates its `CHANGELOG.md` heading
(`## [X.Y.Z] — YYYY-MM-DD`), and is tagged with the plain version (`1.0.0`,
no `v`), once the touchque-ios tag and `com.touchque:touchque-android` of the
versions it names are released.

## Pull requests

- Describe what changed and why. If it's a breaking change, say so and explain
  the migration.
- CI must pass.

## Reporting a security issue

Please don't open a public issue: see
[SECURITY.md](https://github.com/Touchque/touchque-flutter/blob/main/SECURITY.md).
