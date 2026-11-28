import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'models.dart';

/// Your brand on the drop-in screens. Colors are "#RRGGBB" or "#RRGGBBAA".
/// [logo]: a data: URL or a file path. [strings]: any text by name ("%s"
/// placeholders; maps such as `riskReasons` are merged with the defaults).
/// Every screen ends with a small "Secured by Touchque" line; `securedBy`
/// translates it, and a text without the name Touchque shows the default.
class TouchqueTheme {
  /// A theme; anything left out keeps the default look.
  const TouchqueTheme({
    this.accent,
    this.onAccent,
    this.background,
    this.surface,
    this.text,
    this.secondaryText,
    this.danger,
    this.warning,
    this.success,
    this.cornerRadius,
    this.displayName,
    this.logo,
    this.strings = const {},
  });

  /// Buttons, the number boxes' focus and the countdown; default: the workspace's brand color.
  final String? accent;

  /// Text and icons on [accent].
  final String? onAccent;

  /// The screen background.
  final String? background;

  /// Cards and fields on the background.
  final String? surface;

  /// The main text.
  final String? text;

  /// Secondary text.
  final String? secondaryText;

  /// Errors and the warnings that matter most (a fake site, a call going on).
  final String? danger;

  /// Cautions, such as risk reasons.
  final String? warning;

  /// A finished approval.
  final String? success;

  /// The corner radius of cards and buttons.
  final double? cornerRadius;

  /// Your name as the user knows it; default: the workspace's company name.
  final String? displayName;

  /// Your logo, a data: URL or a file path; default: the workspace's logo.
  final String? logo;

  /// Texts by name, replacing the English defaults.
  final Map<String, Object> strings;

  /// The theme as the native SDKs read it; unset values are left out.
  Map<String, Object?> toMap() => {
    'accent': accent,
    'onAccent': onAccent,
    'background': background,
    'surface': surface,
    'text': text,
    'secondaryText': secondaryText,
    'danger': danger,
    'warning': warning,
    'success': success,
    'cornerRadius': cornerRadius,
    'displayName': displayName,
    'logo': logo,
    'strings': strings,
  }..removeWhere((_, v) => v == null);
}

/// Offline codes that refresh without another prompt (see [Touchque.startOfflineCodes]).
class TouchqueOfflineCodes {
  TouchqueOfflineCodes._(this._handle, this._code);

  final String _handle;
  TouchqueOfflineCode _code;

  /// The latest code; [next] replaces it.
  TouchqueOfflineCode get code => _code;

  /// The code for now: call when [TouchqueOfflineCode.validUntil] has passed.
  Future<TouchqueOfflineCode> next() async {
    _code = TouchqueOfflineCode.fromMap(
      await Touchque.instance._call('nextOfflineCode', {'handle': _handle}),
    );
    return _code;
  }

  /// Forget the key (call when the code leaves the screen).
  Future<void> stop() =>
      Touchque.instance._call('stopOfflineCodes', {'handle': _handle});
}

/// Touchque Mobile SDK for Flutter: your app becomes the approver of your users
/// (white-label). A thin layer over the native iOS and Android SDKs.
///
/// ```dart
/// await Touchque.instance.configure();
/// await Touchque.instance.presentApprovals(const TouchqueTheme(accent: '#FF6600'));
/// await Touchque.instance.enroll(tokenFromYourBackend);
/// ```
///
/// Calls fail with a [TouchqueException]. When the Mobile SDK is not enabled
/// for your Touchque workspace, its [TouchqueException.featureRefusal] says why.
///
/// Android: your MainActivity must extend `FlutterFragmentActivity` (BiometricPrompt needs it).
class Touchque {
  Touchque._();

  /// The one SDK instance.
  static final Touchque instance = Touchque._();

  /// The method channel to the native plugin (tests mock it).
  @visibleForTesting
  static const MethodChannel channel = MethodChannel('com.touchque/sdk');

  /// The event channel from the native plugin (tests mock it).
  @visibleForTesting
  static const EventChannel eventChannel = EventChannel(
    'com.touchque/sdk/events',
  );

  final ValueNotifier<TouchqueState> _state = ValueNotifier(
    TouchqueState.empty,
  );
  final StreamController<TouchqueEvent> _events = StreamController.broadcast();
  StreamSubscription<Object?>? _native;

  /// The latest state; use with `ValueListenableBuilder` to rebuild on every change.
  ValueListenable<TouchqueState> get state => _state;

  /// Every event: [TouchqueStateChanged], [TouchqueNewRequest], [TouchqueRequestEnded], [TouchqueUnenrolled].
  Stream<TouchqueEvent> get events => _events.stream;

  Future<Map<String, Object?>> _call(
    String method, [
    Map<String, Object?> args = const {},
  ]) async {
    final value = await _invoke(method, args);
    return (value as Map?)?.cast<String, Object?>() ?? const {};
  }

  Future<Object?> _invoke(
    String method, [
    Map<String, Object?> args = const {},
  ]) async {
    try {
      return await channel.invokeMethod<Object?>(method, args);
    } on PlatformException catch (e) {
      throw TouchqueException(e.code, e.message ?? e.code);
    } on MissingPluginException {
      throw const TouchqueException(
        'not_linked',
        'The Touchque plugin is not in this build. Stop the app and run it again.',
      );
    }
  }

  void _receive(Object? raw) {
    final event = TouchqueEvent.fromMap((raw as Map).cast<String, Object?>());
    if (event == null) return;
    if (event is TouchqueStateChanged) _state.value = event.state;
    _events.add(event);
  }

  /// Call once at start-up, before anything else (again after a hot restart is fine).
  ///
  /// [baseUrl]: the Touchque API, https://api.touchque.com when left out. It
  /// must be https; debug builds also take http for localhost, 127.0.0.1, ::1
  /// and 10.0.2.2. Anything else throws a [TouchqueException] with the code
  /// `insecure_base_url`. [connectInForeground]: stay connected while the app
  /// is in the foreground, so requests arrive without a push (default true).
  /// [promptTitle]: the Face ID / BiometricPrompt title; {title} and {company} are filled in.
  /// [keychainService], [keychainAccessGroup]: where the iOS SDK keeps its secrets.
  Future<TouchqueState> configure({
    String? baseUrl,
    bool? connectInForeground,
    String? promptTitle,
    String? keychainService,
    String? keychainAccessGroup,
  }) async {
    _native ??= eventChannel.receiveBroadcastStream().listen(_receive);
    final state = TouchqueState.fromMap(
      await _call('configure', {
        'baseUrl': ?baseUrl,
        'connectInForeground': ?connectInForeground,
        'promptTitle': ?promptTitle,
        'keychainService': ?keychainService,
        'keychainAccessGroup': ?keychainAccessGroup,
      }),
    );
    _state.value = state;
    return state;
  }

  /// Reads the state from the native SDK now.
  Future<TouchqueState> refreshState() async {
    final state = TouchqueState.fromMap(await _call('state'));
    _state.value = state;
    return state;
  }

  /// Makes this app the approver of the user your backend issued [token] for
  /// with `POST /mobile/enrollments` (in the server SDKs: `createEnrollment` in
  /// Node, PHP and Java, `create_enrollment` in Python and Ruby,
  /// `Mobile.CreateEnrollment` in Go, `Mobile.CreateEnrollmentAsync` in .NET).
  /// Throws `feature_off` while the Mobile SDK is switched off on Touchque.
  Future<TouchqueEnrollment> enroll(String token) async =>
      TouchqueEnrollment.fromMap(await _call('enroll', {'token': token}));

  /// The user signs out of your app: this phone stops approving for them.
  Future<void> unenroll() => _invoke('unenroll');

  /// Asks Touchque whether this phone is still the user's approver.
  Future<TouchqueEnrollment?> refreshEnrollment() async {
    final value = await _invoke('refreshEnrollment');
    return value == null
        ? null
        : TouchqueEnrollment.fromMap((value as Map).cast<String, Object?>());
  }

  /// Your app's push token: the APNs device token (hex) on iOS, the FCM token on Android.
  /// Touchque pushes to it with your APNs key / Firebase service account, or puts it
  /// in the MOBILE_PUSH webhook for your backend to push.
  Future<void> setPushToken(String token) =>
      _invoke('setPushToken', {'token': token});

  /// Pass every notification's data here (received in the foreground, tapped, or
  /// in the background); false when it is not Touchque's. Touchque's push only
  /// wakes the SDK: the request itself comes over the encrypted connection, never in the push.
  Future<bool> handlePush(Map<String, Object?> data) async =>
      await _invoke('handlePush', {'data': data}) == true;

  /// Whether a notification's data is Touchque's (the "touchque" key).
  /// The same check as the native SDKs' [handlePush]: a JSON object with "v" at its top level.
  bool isTouchquePush(Map<String, Object?>? data) {
    final raw = data?['touchque'];
    if (raw is Map) return raw.containsKey('v');
    if (raw is! String) return false;
    try {
      final payload = jsonDecode(raw);
      return payload is Map && payload.containsKey('v');
    } on FormatException {
      return false;
    }
  }

  /// Connects to Touchque now (it also connects by itself in the foreground).
  Future<void> connect() => _invoke('connect');

  /// Closes the connection until the next [connect], push or return to the foreground.
  Future<void> disconnect() => _invoke('disconnect');

  /// Approves after Face ID / BiometricPrompt. [number]: what the other screen
  /// shows (number matching). [code]: the code the user received, when asked.
  /// [answers]: yes (true) / no (false) to each of `request.questions`, by id.
  /// The hardware key signs exactly what was shown.
  Future<TouchqueOutcome> approve(
    String requestId, {
    String? number,
    String? code,
    Map<String, bool>? answers,
  }) async => TouchqueOutcome.fromMap(
    await _call('approve', {
      'requestId': requestId,
      'number': ?number,
      'code': ?code,
      'answers': ?answers,
    }),
  );

  /// [TouchqueRejectReason.notMe] and [TouchqueRejectReason.coached] also freeze approvals and tell your backend.
  Future<TouchqueOutcome> reject(
    String requestId, {
    TouchqueRejectReason reason = TouchqueRejectReason.decline,
  }) async => TouchqueOutcome.fromMap(
    await _call('reject', {'requestId': requestId, 'reason': reason.wire}),
  );

  /// Answers "Was this you?": yes is signed (refused while a call goes on); no takes the approval back.
  Future<void> reconfirm(String requestId, {required bool yes}) =>
      _invoke('reconfirm', {'requestId': requestId, 'yes': yes});

  /// Ask again later (it stays pending for up to 12 hours).
  Future<void> postponeReconfirmation() => _invoke('postponeReconfirmation');

  /// A time-based code for when the phone is offline (one biometric prompt).
  /// Throws `offline_not_ready` when this phone has no usable offline key.
  Future<TouchqueOfflineCode> offlineCode() async =>
      TouchqueOfflineCode.fromMap(await _call('offlineCode'));

  /// One biometric prompt, then a fresh code every 30 seconds until [TouchqueOfflineCodes.stop].
  /// Throws `offline_not_ready` when this phone has no usable offline key.
  Future<TouchqueOfflineCodes> startOfflineCodes() async {
    final started = await _call('startOfflineCodes');
    return TouchqueOfflineCodes._(
      started['handle'] as String,
      TouchqueOfflineCode.fromMap(
        (started['code'] as Map).cast<String, Object?>(),
      ),
    );
  }

  /// Opens a Touchque offline QR your app scanned (no prompt). Throws
  /// `offline_qr_invalid` (not a Touchque offline QR), `not_for_this_phone`
  /// (made for another phone or user), `offline_keys_renewed` (made for keys
  /// this phone has renewed since) or `offline_not_ready`.
  Future<TouchqueOfflineChallenge> openOfflineQR(String text) async =>
      TouchqueOfflineChallenge.fromMap(
        await _call('openOfflineQR', {'text': text}),
      );

  /// The code to type on the other screen (biometric prompt). [pick]: the number chosen, with number matching.
  /// Throws the same offline codes as [openOfflineQR].
  Future<String> offlineQRCode(String challengeId, {String? pick}) async =>
      await _invoke('offlineQRCode', {
            'challengeId': challengeId,
            'pick': ?pick,
          })
          as String;

  /// The drop-in native screens: every request and "Was this you?" shows over
  /// your app, one at a time, in your brand. Call once after [configure].
  Future<void> presentApprovals([
    TouchqueTheme theme = const TouchqueTheme(),
  ]) => _invoke('presentApprovals', {'theme': theme.toMap()});

  /// Stops showing the drop-in screens (see [presentApprovals]).
  Future<void> dismissApprovals() => _invoke('dismissApprovals');

  /// The native offline code screen, over your app.
  Future<void> showOfflineCode([TouchqueTheme theme = const TouchqueTheme()]) =>
      _invoke('showOfflineCode', {'theme': theme.toMap()});
}
