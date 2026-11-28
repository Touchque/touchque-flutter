// What the Touchque Mobile SDK reports. Built from the plain maps the native
// SDKs send (TouchqueBridge); times arrive as milliseconds since 1970.

/// @docImport 'touchque.dart';
library;

DateTime _time(Object? ms) =>
    DateTime.fromMillisecondsSinceEpoch((ms as num?)?.toInt() ?? 0);
Map<String, Object?> _map(Object? value) =>
    (value as Map?)?.cast<String, Object?>() ?? const {};
List<Map<String, Object?>> _list(Object? value) =>
    ((value as List?) ?? const []).map(_map).toList();
List<String> _strings(Object? value) =>
    ((value as List?) ?? const []).whereType<String>().toList();

/// A label and value rendered by the Touchque server; the approval signs them exactly as shown.
class TouchqueDetail {
  /// A detail as the server rendered it.
  const TouchqueDetail(this.label, this.value);

  /// What the value is, e.g. "New delivery address".
  final String label;

  /// The value itself, e.g. "12 Harbour Road, Bristol".
  final String value;

  /// Reads a list of `{label, value}` maps; anything else gives an empty list.
  static List<TouchqueDetail> listFrom(Object? value) => _list(value)
      .map((d) => TouchqueDetail('${d['label'] ?? ''}', '${d['value'] ?? ''}'))
      .toList();
}

/// A yes/no question asked before approve (Second Thought).
class TouchqueQuestion {
  /// A question of the request's action type.
  const TouchqueQuestion(this.id, this.text);

  /// The key to answer it by in [Touchque.approve]'s `answers`.
  final String id;

  /// The question, in the action type's language.
  final String text;
}

/// A request your user is asked to approve (a sign-in, a payment, a new address, an AI agent's request…).
class TouchqueRequest {
  /// Reads a request from the map the native SDK sends.
  TouchqueRequest.fromMap(Map<String, Object?> m)
    : id = m['id'] as String,
      type = m['type'] as String? ?? 'LOGIN',
      title = m['title'] as String? ?? '',
      summary = m['summary'] as String? ?? '',
      critical = m['critical'] == true,
      externalUsername = m['externalUsername'] as String? ?? '',
      integrationId = m['integrationId'] as String? ?? '',
      companyName = m['companyName'] as String? ?? '',
      brandColor = m['brandColor'] as String? ?? '#007AFF',
      referenceId = m['referenceId'] as String?,
      createdAt = _time(m['createdAt']),
      expiresAt = _time(m['expiresAt']),
      details = TouchqueDetail.listFrom(m['details']),
      origin = TouchqueOrigin._(_map(m['origin'])),
      numberDigits = (m['numberDigits'] as num?)?.toInt(),
      risk = m['risk'] == null ? null : TouchqueRisk._(_map(m['risk'])),
      mirror = m['mirror'] == null ? null : TouchqueMirror._(_map(m['mirror'])),
      codeReply = m['codeReply'] == null
          ? null
          : TouchqueCodeReply._(_map(m['codeReply'])),
      callAware = m['callAware'] == true,
      questions = _list(
        m['questions'],
      ).map((q) => TouchqueQuestion('${q['id']}', '${q['text']}')).toList();

  /// The request id: pass it to [Touchque.approve] and [Touchque.reject].
  final String id;

  /// The action type key ("LOGIN", "CHANGE_ADDRESS", …).
  final String type;

  /// The action type's display name, e.g. "Change delivery address".
  final String title;

  /// The action type's description (may be empty).
  final String summary;

  /// The workspace marked this action type critical.
  final bool critical;

  /// Your identifier for the user, as your backend enrolled them.
  final String externalUsername;

  /// The Touchque workspace (integration) that asked.
  final String integrationId;

  /// The name of the company that asked.
  final String companyName;

  /// The workspace's brand color (hex).
  final String brandColor;

  /// Your backend's own reference (an order id, a transaction id), if it sent one.
  final String? referenceId;

  /// When the request was created.
  final DateTime createdAt;

  /// When the request expires; it cannot be approved after that.
  final DateTime expiresAt;

  /// What the user approves, exactly as the server rendered it.
  final List<TouchqueDetail> details;

  /// Where the request came from.
  final TouchqueOrigin origin;

  /// Number matching: how many digits the user types from the other screen (the number never reaches the phone).
  final int? numberDigits;

  /// What the server noticed about the request, if anything.
  final TouchqueRisk? risk;

  /// Mirror Alarm's verdict on the page that asked, if it checked one.
  final TouchqueMirror? mirror;

  /// Set when the user must type back a code they received.
  final TouchqueCodeReply? codeReply;

  /// Vishing Shield: the phone's call and screen-share context is signed with the approval.
  final bool callAware;

  /// Second Thought: each question needs a yes or no before approve.
  final List<TouchqueQuestion> questions;

  /// Number matching is on: pass the number from the other screen to [Touchque.approve].
  bool get asksNumber => (numberDigits ?? 0) > 0;

  /// The request can no longer be approved.
  bool get isExpired => !expiresAt.isAfter(DateTime.now());
}

/// Where the request came from (parsed from the requester's browser).
class TouchqueOrigin {
  TouchqueOrigin._(Map<String, Object?> m)
    : location = m['location'] as String?,
      ip = m['ip'] as String?,
      browser = m['browser'] as String?,
      os = m['os'] as String?,
      deviceType = m['deviceType'] as String?,
      summary = m['summary'] as String?;

  /// An approximate place, e.g. "Bristol, United Kingdom".
  final String? location;

  /// The requester's IP address.
  final String? ip;

  /// The requester's browser, e.g. "Chrome".
  final String? browser;

  /// The requester's operating system, e.g. "Windows".
  final String? os;

  /// "mobile" | "tablet" | "desktop"
  final String? deviceType;

  /// e.g. "Chrome · Windows"
  final String? summary;
}

/// What the server noticed (never the score).
class TouchqueRisk {
  TouchqueRisk._(Map<String, Object?> m)
    : level = m['level'] as String? ?? 'none',
      reasons = _strings(m['reasons']);

  /// "none" | "elevated" | "high"
  final String level;

  /// Reason codes, most important first, e.g. "new_country".
  final List<String> reasons;
}

/// Mirror Alarm: the page that asked is a fake site when [isPhishing]; approving is impossible.
class TouchqueMirror {
  TouchqueMirror._(Map<String, Object?> m)
    : verdict = m['verdict'] as String? ?? '',
      host = m['host'] as String?,
      isPhishing = m['isPhishing'] == true;

  /// The server's verdict on the page.
  final String verdict;

  /// The page's host, to show as text only (never as a link).
  final String? host;

  /// The page is a phishing proxy of the real site.
  final bool isPhishing;
}

/// The user types back a code they received (encrypted on the phone).
class TouchqueCodeReply {
  TouchqueCodeReply._(Map<String, Object?> m)
    : channel = m['channel'] as String?,
      target = m['target'] as String?,
      minLength = (m['minLength'] as num?)?.toInt() ?? 4,
      maxLength = (m['maxLength'] as num?)?.toInt() ?? 12,
      numeric = m['numeric'] == true;

  /// How the code was sent: "sms" | "whatsapp" | "email" | "app" | "backup" | "other".
  final String? channel;

  /// Where it was sent, masked.
  final String? target;

  /// The shortest code accepted.
  final int minLength;

  /// The longest code accepted.
  final int maxLength;

  /// The code is digits only.
  final bool numeric;
}

/// The user this app approves for.
class TouchqueEnrollment {
  /// Reads an enrollment from the map the native SDK sends.
  TouchqueEnrollment.fromMap(Map<String, Object?> m)
    : deviceId = m['deviceId'] as String,
      externalUsername = m['externalUsername'] as String? ?? '',
      integrationId = m['integrationId'] as String? ?? '',
      companyName = m['companyName'] as String? ?? '',
      brandColor = m['brandColor'] as String? ?? '#007AFF',
      hardwareKey = m['hardwareKey'] == true,
      attestation = m['attestation'] as String?;

  /// This phone's device id at Touchque.
  final String deviceId;

  /// Your identifier for the user.
  final String externalUsername;

  /// The Touchque workspace (integration) the user belongs to.
  final String integrationId;

  /// The workspace's company name.
  final String companyName;

  /// The workspace's brand color (hex).
  final String brandColor;

  /// Approvals are signed by a Secure Enclave / Android Keystore key.
  final bool hardwareKey;

  /// "apple-appattest" / "android-key" when the app was proven genuine at enrollment.
  final String? attestation;
}

/// How a decision ended.
sealed class TouchqueOutcome {
  const TouchqueOutcome();

  /// Reads an outcome from the map the native SDK sends.
  factory TouchqueOutcome.fromMap(Map<String, Object?> m) =>
      switch (m['status']) {
        'approved' => TouchqueApproved(provisional: m['provisional'] == true),
        'rejected' => const TouchqueRejected(),
        _ => TouchqueRefused(
          m['code'] as String?,
          m['message'] as String? ?? '',
          retryable: m['retryable'] == true,
        ),
      };

  /// The request is still waiting and the user can answer it again (see
  /// [TouchqueRefused.retryable]); false for an approval or a rejection.
  bool get retryable => false;
}

/// Approved. [provisional]: during a call or with a risky answer; "Was this you?" follows.
class TouchqueApproved extends TouchqueOutcome {
  /// An approval.
  const TouchqueApproved({required this.provisional});

  /// The approval waits for "Was this you?" (see [TouchqueState.dueReconfirmation]).
  final bool provisional;
}

/// Rejected by the user.
class TouchqueRejected extends TouchqueOutcome {
  /// A rejection.
  const TouchqueRejected();
}

/// Not approved: [code] says why (CHALLENGE_MISMATCH, REQUEST_EXPIRED,
/// VISHING_SUSPECTED, RISK_ENGINE_UNAVAILABLE, TIMEOUT…).
class TouchqueRefused extends TouchqueOutcome {
  /// A refusal.
  const TouchqueRefused(this.code, this.message, {this.retryable = false});

  /// The server's code, or the SDK's own (NOT_CONNECTED, TIMEOUT), when there is one.
  final String? code;

  /// The server's or the SDK's text, for your logs; show your own words to the user.
  final String message;

  /// True when the request is still waiting and the user can answer it again:
  /// the connection dropped, the answer timed out, or the server wants a check
  /// done once more. The request stays in [TouchqueState.requests]. False when
  /// this request is over.
  @override
  final bool retryable;
}

/// Why the user said no: [notMe] and [coached] also freeze approvals and tell your backend.
enum TouchqueRejectReason {
  /// A plain "no".
  decline('decline'),

  /// "This wasn't me".
  notMe('not_me'),

  /// "Someone on the phone told me to approve": reported as a scam attempt.
  coached('coached');

  const TouchqueRejectReason(this.wire);

  /// The value sent to the native SDK.
  final String wire;
}

/// An approval given during a call (or with a risky answer), waiting for "Was this you?".
class TouchqueReconfirmation {
  /// Reads a reconfirmation from the map the native SDK sends.
  TouchqueReconfirmation.fromMap(Map<String, Object?> m)
    : requestId = m['requestId'] as String,
      title = m['title'] as String? ?? '',
      companyName = m['companyName'] as String? ?? '',
      approvedAt = _time(m['approvedAt']),
      context = m['context'] as String?,
      situation = m['situation'] as String? ?? 'call';

  /// The approved request: pass it to [Touchque.reconfirm].
  final String requestId;

  /// The action type's display name.
  final String title;

  /// The name of the company that asked.
  final String companyName;

  /// When the user approved.
  final DateTime approvedAt;

  /// The call and screen-share context signed with the approval.
  final String? context;

  /// "call" | "screen" | "remote" | "answers"
  final String situation;
}

/// A time-based offline code.
class TouchqueOfflineCode {
  /// Reads an offline code from the map the native SDK sends.
  TouchqueOfflineCode.fromMap(Map<String, Object?> m)
    : code = m['code'] as String? ?? '',
      formatted = m['formatted'] as String? ?? '',
      validUntil = _time(m['validUntil']),
      anchored = m['anchored'] == true,
      clockSkew = m['clockSkewMs'] == null
          ? null
          : Duration(milliseconds: (m['clockSkewMs'] as num).toInt());

  /// 7 characters; show [formatted] ("ABC-DEFG").
  final String code;

  /// The code to show, e.g. "ABC-DEFG".
  final String formatted;

  /// When the next code takes over.
  final DateTime validUntil;

  /// False when the phone has not reached Touchque since it restarted (the code follows the phone's clock).
  final bool anchored;

  /// How far the phone's clock is off (positive: ahead), when known.
  final Duration? clockSkew;
}

/// A Touchque offline QR (TQ2) opened on this phone.
class TouchqueOfflineChallenge {
  /// Reads an offline challenge from the map the native SDK sends.
  TouchqueOfflineChallenge.fromMap(Map<String, Object?> m)
    : id = m['id'] as String,
      companyName = m['companyName'] as String? ?? '',
      externalUsername = m['externalUsername'] as String? ?? '',
      type = m['type'] as String? ?? '',
      title = m['title'] as String? ?? '',
      critical = m['critical'] == true,
      details = TouchqueDetail.listFrom(m['details']),
      location = m['location'] as String?,
      device = m['device'] as String?,
      ip = m['ip'] as String?,
      expiresAt = _time(m['expiresAt']),
      numberChoices = m['numberChoices'] == null
          ? null
          : _strings(m['numberChoices']);

  /// The challenge id: pass it to [Touchque.offlineQRCode].
  final String id;

  /// The name of the company that asked.
  final String companyName;

  /// Your identifier for the user.
  final String externalUsername;

  /// The action type key.
  final String type;

  /// The action type's display name.
  final String title;

  /// The workspace marked this action type critical.
  final bool critical;

  /// What the user approves, exactly as shown under the QR.
  final List<TouchqueDetail> details;

  /// An approximate place of the screen that shows the QR.
  final String? location;

  /// The device that shows the QR.
  final String? device;

  /// The IP address of the device that shows the QR.
  final String? ip;

  /// When the QR expires.
  final DateTime expiresAt;

  /// Number matching: the user picks the number shown under the QR.
  final List<String>? numberChoices;
}

/// Everything the SDK knows right now.
class TouchqueState {
  /// Reads the state from the map the native SDK sends.
  TouchqueState.fromMap(Map<String, Object?> m)
    : platform = m['platform'] as String? ?? '',
      version = m['version'] as String? ?? '',
      enrollment = m['enrollment'] == null
          ? null
          : TouchqueEnrollment.fromMap(_map(m['enrollment'])),
      requests = _list(m['requests']).map(TouchqueRequest.fromMap).toList(),
      connectionState = m['connectionState'] as String? ?? 'disconnected',
      dueReconfirmation = m['dueReconfirmation'] == null
          ? null
          : TouchqueReconfirmation.fromMap(_map(m['dueReconfirmation'])),
      pendingReconfirmations = _list(
        m['pendingReconfirmations'],
      ).map(TouchqueReconfirmation.fromMap).toList(),
      onCall = m['onCall'] == true,
      screenShared = m['screenShared'] == true,
      keysLost = m['keysLost'] == true;

  /// The state before [Touchque.configure].
  static final TouchqueState empty = TouchqueState.fromMap(const {});

  /// "ios" | "android"
  final String platform;

  /// The native SDK's version.
  final String version;

  /// The user this phone approves for; null when not enrolled.
  final TouchqueEnrollment? enrollment;

  /// Requests waiting for the user, newest first.
  final List<TouchqueRequest> requests;

  /// "disconnected" | "connecting" | "connected" | "reconnecting"
  final String connectionState;

  /// An approval whose "Was this you?" is due now.
  final TouchqueReconfirmation? dueReconfirmation;

  /// Approvals still waiting for "Was this you?".
  final List<TouchqueReconfirmation> pendingReconfirmations;

  /// A phone call is going on.
  final bool onCall;

  /// The screen is being shared or recorded.
  final bool screenShared;

  /// The hardware key is gone (the screen lock was removed): enroll again.
  final bool keysLost;

  /// This phone approves for a user.
  bool get isEnrolled => enrollment != null;
}

/// What happened: a new [TouchqueState], a new request, an outcome or the end of the enrollment.
sealed class TouchqueEvent {
  const TouchqueEvent();

  /// Reads an event from the map the native SDK sends; null for an event this version does not know.
  static TouchqueEvent? fromMap(Map<String, Object?> m) => switch (m['type']) {
    'state' => TouchqueStateChanged(TouchqueState.fromMap(m)),
    'request' => TouchqueNewRequest(
      TouchqueRequest.fromMap(_map(m['request'])),
    ),
    'outcome' => TouchqueRequestEnded(
      '${m['requestId']}',
      TouchqueOutcome.fromMap(_map(m['outcome'])),
    ),
    'unenrolled' => TouchqueUnenrolled('${m['reason']}'),
    _ => null,
  };
}

/// The state changed; [Touchque.state] has the new one too.
class TouchqueStateChanged extends TouchqueEvent {
  /// A state change.
  const TouchqueStateChanged(this.state);

  /// The new state.
  final TouchqueState state;
}

/// A new request reached the phone.
class TouchqueNewRequest extends TouchqueEvent {
  /// A new request.
  const TouchqueNewRequest(this.request);

  /// The request.
  final TouchqueRequest request;
}

/// A request was answered, here or by the drop-in screens.
class TouchqueRequestEnded extends TouchqueEvent {
  /// The end of a request.
  const TouchqueRequestEnded(this.requestId, this.outcome);

  /// The request's id.
  final String requestId;

  /// How it ended.
  final TouchqueOutcome outcome;
}

/// The enrollment ended on the server (replaced, removed, signed out).
class TouchqueUnenrolled extends TouchqueEvent {
  /// The end of the enrollment.
  const TouchqueUnenrolled(this.reason);

  /// Why it ended.
  final String reason;
}

/// Why Touchque refused the Mobile SDK for the organization behind this app.
///
/// The SDK's own calls get only [off]: [Touchque.enroll] throws it while the
/// Mobile SDK is switched off on Touchque. [notInPlan] and [readOnly] come
/// from your backend's calls (`POST /mobile/enrollments` and the other API-key
/// calls), which can pass them on to the app.
enum TouchqueFeatureRefusal {
  /// `feature_not_in_plan`: not in the organization's plan.
  notInPlan,

  /// `feature_read_only`: being turned off; reads work, changes are refused.
  readOnly,

  /// `feature_off`: the Mobile SDK is switched off on Touchque.
  off,
}

/// A failed call. [code] is stable: "authentication_cancelled", "not_enrolled",
/// "invalid_number", "insecure_base_url", "tls_pin_mismatch", "offline_not_ready",
/// a server code… (the README lists them).
class TouchqueException implements Exception {
  /// A failure with its stable [code].
  const TouchqueException(this.code, this.message);

  /// The stable, machine-readable code to branch on.
  final String code;

  /// A message you can log or show.
  final String message;

  /// Set when the organization cannot use the Mobile SDK here; the enrollment
  /// on this phone stays. Null for other errors.
  TouchqueFeatureRefusal? get featureRefusal => switch (code) {
    'feature_not_in_plan' => TouchqueFeatureRefusal.notInPlan,
    'feature_read_only' => TouchqueFeatureRefusal.readOnly,
    'feature_off' => TouchqueFeatureRefusal.off,
    _ => null,
  };

  @override
  String toString() => 'TouchqueException($code): $message';
}
