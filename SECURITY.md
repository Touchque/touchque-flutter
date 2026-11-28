# Security Policy

Touchque is a 2FA/authentication product. We take reports about this SDK
seriously and will respond quickly.

## Reporting a vulnerability

**Do not open a public GitHub issue for a security report.**

Email **security@touchque.com** with:

- A description of the issue and its impact.
- Steps to reproduce (a minimal example is ideal).
- The version affected.

We aim to acknowledge reports within 2 business days and to ship a fix or
mitigation within 90 days of a confirmed report, sooner when the severity calls
for it. We'll credit you in the release notes unless you ask us not to.

## Scope

In scope: this package (touchque_flutter) and its published releases: the Dart
API, the platform channels and the plugin's Android and iOS code. Reports about
the native SDKs it uses (touchque-ios, touchque-android) are welcome at the same
address.

Out of scope: the Touchque API itself, the dashboard and the Touchque app.
Report those to the same address; they are a separate codebase with their own
release cycle.

## Supported versions

We support the latest major version. Fixes for older majors are made at our
discretion, by severity.

## Design notes for reviewers

- Your Touchque API key and secret stay on your backend. The app only receives
  one-time enrollment tokens that your backend asks for
  (`POST /mobile/enrollments`): each works once, for one user, for a limited
  time (10 minutes by default).
- Requests reach the app over an end-to-end encrypted connection. A push only
  wakes the SDK: it carries no secret, no request details and no matching
  number.
- Approvals are signed by a hardware key (Secure Enclave / Android Keystore)
  over exactly what was shown, after Face ID or BiometricPrompt.
- The Touchque API is reached over https only: `configure` refuses any other
  `baseUrl` (`insecure_base_url`), except plain http to localhost, 127.0.0.1,
  ::1 and 10.0.2.2 in debug builds. For touchque.com and its subdomains the
  native SDKs pin the TLS root keys of Let's Encrypt (ISRG) and Google Trust
  Services; a pin failure is the error code `tls_pin_mismatch`. A `baseUrl`
  outside touchque.com uses the system's trust only.
- The plugin holds no secrets of its own: it passes calls and events between
  Dart and the native SDKs' `TouchqueBridge`, which protect their secrets with
  the iOS Keychain and the Android Keystore.
