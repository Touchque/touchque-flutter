# Changelog

All notable changes to this project will be documented in this file. The
format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] — 2026-11-28

First release of the Touchque Mobile SDK for Flutter (`touchque_flutter`): your own app approves for your users.

### Added
- `Touchque.instance`: `configure`, `refreshState`, `enroll`, `unenroll`, `refreshEnrollment`, `setPushToken`,
  `handlePush`, `isTouchquePush`, `approve`, `reject`, `reconfirm`, `postponeReconfirmation`, `offlineCode`,
  `startOfflineCodes`, `openOfflineQR`, `offlineQRCode`, `connect` and `disconnect`.
- The drop-in native approval screens (SwiftUI on iOS, Jetpack Compose on Android) with `presentApprovals(theme)`,
  `dismissApprovals()` and `showOfflineCode(theme)`, themed with `TouchqueTheme`. Every screen ends with a small
  "Secured by Touchque" line in your colors.
- `state` (a `ValueListenable<TouchqueState>`) and `events` (new requests, outcomes, the end of an enrollment). Every
  Flutter engine in the app gets them, including the background engine `firebase_messaging` starts.
- `TouchqueOutcome.retryable`: true when a refused answer can be tried again and the request is still waiting.
- `TouchqueException` with stable codes, among them `insecure_base_url` (`configure` takes https only, and plain http
  for localhost, 127.0.0.1, ::1 and 10.0.2.2 in debug builds), `tls_pin_mismatch` and the offline codes
  `offline_not_ready`, `not_for_this_phone`, `offline_qr_invalid` and `offline_keys_renewed`; `featureRefusal`
  (`notInPlan`, `readOnly`, `off`) when the organization cannot use the Mobile SDK, and the enrollment on the phone
  stays.
- Number matching, Vishing Shield, Second Thought, Mirror Alarm and offline codes, from the native Touchque SDKs
  (`TouchqueBridge`): touchque-ios 1.0.x through Swift Package Manager or CocoaPods, and
  `com.touchque:touchque-android:1.0.0`.
- The Demo Shop example app with its demo backend (`example/`).
