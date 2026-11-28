import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:touchque_flutter/touchque_flutter.dart';

// The native side as the plugin's Dart code sees it: maps in, maps out, events as maps.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  final replies = <String, Object?>{};
  final failures = <String, PlatformException>{};
  late StreamController<Object?> native;

  Map<String, Object?> state({
    bool onCall = false,
    List<Map<String, Object?>> requests = const [],
  }) => {
    'platform': 'android',
    'version': '1.0.0',
    'enrollment': null,
    'requests': requests,
    'connectionState': 'connected',
    'dueReconfirmation': null,
    'pendingReconfirmations': [],
    'onCall': onCall,
    'screenShared': false,
    'keysLost': false,
  };

  final request = <String, Object?>{
    'id': 'r1',
    'type': 'CHANGE_ADDRESS',
    'title': 'Change delivery address',
    'summary': '',
    'critical': true,
    'externalUsername': 'ada',
    'integrationId': 'i1',
    'companyName': 'Demo Shop',
    'brandColor': '#0A7AFF',
    'referenceId': null,
    'createdAt': 1793008800000,
    'expiresAt': 1793008830000,
    'details': [
      {'label': 'New delivery address', 'value': '12 Harbour Road, Bristol'},
    ],
    'origin': {
      'location': null,
      'ip': null,
      'browser': 'Chrome',
      'os': 'Windows',
      'deviceType': 'desktop',
      'summary': 'Chrome · Windows',
    },
    'numberDigits': 2,
    'risk': {
      'level': 'elevated',
      'reasons': ['new_country'],
    },
    'mirror': null,
    'codeReply': null,
    'callAware': true,
    'questions': [
      {'id': 'someone_guiding', 'text': 'Is someone telling you to do this?'},
    ],
  };

  setUpAll(() {
    native = StreamController<Object?>.broadcast();
    messenger.setMockMethodCallHandler(Touchque.channel, (call) async {
      calls.add(call);
      final failure = failures[call.method];
      if (failure != null) throw failure;
      return replies[call.method];
    });
    messenger.setMockStreamHandler(
      Touchque.eventChannel,
      MockStreamHandler.inline(
        onListen: (_, sink) => native.stream.listen(sink.success),
      ),
    );
  });

  setUp(() {
    calls.clear();
    failures.clear();
  });

  // configure() subscribes to the native events: a test that feeds events calls it
  // first, so it passes alone and in any order.
  Future<void> configured() async {
    replies['configure'] = state();
    await Touchque.instance.configure();
    calls.clear();
  }

  test(
    'configure sends only what is set, then follows the state events',
    () async {
      replies['configure'] = state();
      await Touchque.instance.configure(
        baseUrl: 'https://touchque.example.com',
        promptTitle: 'Approve: {title}',
      );
      expect(calls.single.arguments, {
        'baseUrl': 'https://touchque.example.com',
        'promptTitle': 'Approve: {title}',
      });
      expect(Touchque.instance.state.value.connectionState, 'connected');

      final seen = <TouchqueEvent>[];
      final sub = Touchque.instance.events.listen(seen.add);
      native.add({
        'type': 'state',
        ...state(onCall: true, requests: [request]),
      });
      native.add({
        'type': 'outcome',
        'requestId': 'r1',
        'outcome': {'status': 'approved', 'provisional': true},
      });
      await pumpEventQueue();
      await sub.cancel();

      final now = Touchque.instance.state.value;
      expect(now.onCall, isTrue);
      expect(
        now.requests.single.expiresAt,
        DateTime.fromMillisecondsSinceEpoch(1793008830000),
      );
      expect(now.requests.single.asksNumber, isTrue);
      expect(now.requests.single.risk?.reasons, ['new_country']);
      expect(now.requests.single.questions.single.id, 'someone_guiding');
      expect(
        now.requests.single.details.single.value,
        '12 Harbour Road, Bristol',
      );
      expect(now.requests.single.origin.summary, 'Chrome · Windows');
      expect(
        seen.whereType<TouchqueRequestEnded>().single.outcome,
        isA<TouchqueApproved>().having(
          (o) => o.provisional,
          'provisional',
          true,
        ),
      );
    },
  );

  test(
    'events this version does not know are skipped; unenrolled is passed on',
    () async {
      await configured();
      final seen = <TouchqueEvent>[];
      final sub = Touchque.instance.events.listen(seen.add);
      native.add({'type': 'something_new', 'value': 1});
      native.add({'type': 'unenrolled', 'reason': 'replaced'});
      await pumpEventQueue();
      await sub.cancel();
      expect(
        seen.single,
        isA<TouchqueUnenrolled>().having((e) => e.reason, 'reason', 'replaced'),
      );
    },
  );

  test('approve and reject send the request id and options', () async {
    replies['approve'] = {
      'status': 'refused',
      'code': 'CHALLENGE_MISMATCH',
      'message': 'The number did not match.',
    };
    replies['reject'] = {'status': 'rejected'};
    final outcome = await Touchque.instance.approve(
      'r1',
      number: '42',
      answers: {'someone_guiding': false},
    );
    expect(
      outcome,
      isA<TouchqueRefused>().having(
        (o) => o.code,
        'code',
        'CHALLENGE_MISMATCH',
      ),
    );
    expect(
      await Touchque.instance.reject(
        'r1',
        reason: TouchqueRejectReason.coached,
      ),
      isA<TouchqueRejected>(),
    );
    expect(calls.map((c) => c.arguments).toList(), [
      {
        'requestId': 'r1',
        'number': '42',
        'answers': {'someone_guiding': false},
      },
      {'requestId': 'r1', 'reason': 'coached'},
    ]);
  });

  test('native errors become TouchqueException with the stable code', () async {
    failures['enroll'] = PlatformException(
      code: 'token_used',
      message: 'This enrollment token was already used.',
    );
    await expectLater(
      Touchque.instance.enroll('tqe_x'),
      throwsA(
        isA<TouchqueException>().having((e) => e.code, 'code', 'token_used'),
      ),
    );
  });

  test('offline codes keep their handle', () async {
    replies['startOfflineCodes'] = {
      'handle': 'h1',
      'code': {
        'code': 'ABCDEFG',
        'formatted': 'ABC-DEFG',
        'validUntil': 1,
        'anchored': true,
      },
    };
    replies['nextOfflineCode'] = {
      'code': 'HJKMNPQ',
      'formatted': 'HJK-MNPQ',
      'validUntil': 2,
      'anchored': true,
      'clockSkewMs': 120000,
    };
    final codes = await Touchque.instance.startOfflineCodes();
    expect(codes.code.formatted, 'ABC-DEFG');
    expect((await codes.next()).clockSkew, const Duration(minutes: 2));
    await codes.stop();
    expect(calls.skip(1).map((c) => c.arguments).toList(), [
      {'handle': 'h1'},
      {'handle': 'h1'},
    ]);
  });

  test('theme and push helpers', () {
    expect(
      const TouchqueTheme(
        accent: '#FF6600',
        strings: {'approve': 'Confirm'},
      ).toMap(),
      {
        'accent': '#FF6600',
        'strings': {'approve': 'Confirm'},
      },
    );
    expect(
      Touchque.instance.isTouchquePush({
        'touchque': '{"v":1,"k":"approval","did":"d1"}',
      }),
      isTrue,
    );
    expect(
      Touchque.instance.isTouchquePush({
        'touchque': {'v': 1},
      }),
      isTrue,
    );
    expect(Touchque.instance.isTouchquePush({'title': 'Sale'}), isFalse);
  });

  test(
    'isTouchquePush agrees with the native check: a JSON object with a top-level "v"',
    () {
      bool push(Object? raw) =>
          Touchque.instance.isTouchquePush({'touchque': raw});
      expect(
        push('{"k":"approval",\n  "v":1}'),
        isTrue,
      ); // pretty-printed by a backend
      expect(push(' {"v":1,"did":"d1"} '), isTrue);
      expect(push('{"x":{"v":1}}'), isFalse); // "v" only in a nested object
      expect(push('{"v":1'), isFalse); // truncated
      expect(push('[{"v":1}]'), isFalse);
      expect(push('"v"'), isFalse);
      expect(push(1), isFalse);
      expect(push(null), isFalse);
      expect(Touchque.instance.isTouchquePush(null), isFalse);
    },
  );

  test('a Mobile SDK refusal is told apart by its code', () {
    expect(
      const TouchqueException(
        'feature_not_in_plan',
        'Not in the plan.',
      ).featureRefusal,
      TouchqueFeatureRefusal.notInPlan,
    );
    expect(
      const TouchqueException('feature_read_only', 'Read-only.').featureRefusal,
      TouchqueFeatureRefusal.readOnly,
    );
    expect(
      const TouchqueException('feature_off', 'Off.').featureRefusal,
      TouchqueFeatureRefusal.off,
    );
    expect(
      const TouchqueException('network', 'No connection.').featureRefusal,
      isNull,
    );
  });

  group('retryable refusals', () {
    test('the native "retryable" flag reaches the outcome', () async {
      replies['approve'] = {
        'status': 'refused',
        'code': 'RISK_ENGINE_UNAVAILABLE',
        'message': 'Verification service is temporarily unavailable.',
        'retryable': true,
      };
      final outcome = await Touchque.instance.approve('r1');
      expect(
        outcome,
        isA<TouchqueRefused>()
            .having((o) => o.code, 'code', 'RISK_ENGINE_UNAVAILABLE')
            .having((o) => o.retryable, 'retryable', isTrue),
      );
      expect(outcome.retryable, isTrue);
    });

    test('false without the flag and for other outcomes', () {
      expect(
        TouchqueOutcome.fromMap({
          'status': 'refused',
          'code': 'CHALLENGE_MISMATCH',
          'message': 'The number did not match.',
          'retryable': false,
        }).retryable,
        isFalse,
      );
      expect(
        TouchqueOutcome.fromMap({'status': 'refused', 'message': 'No.'}),
        isA<TouchqueRefused>()
            .having((o) => o.code, 'code', isNull)
            .having((o) => o.retryable, 'retryable', isFalse),
      );
      expect(
        TouchqueOutcome.fromMap({
          'status': 'approved',
          'provisional': false,
        }).retryable,
        isFalse,
      );
      expect(
        TouchqueOutcome.fromMap({'status': 'rejected'}).retryable,
        isFalse,
      );
    });

    test('an outcome event carries the flag too', () async {
      await configured();
      final ended = Touchque.instance.events
          .where((e) => e is TouchqueRequestEnded)
          .cast<TouchqueRequestEnded>()
          .first;
      native.add({
        'type': 'outcome',
        'requestId': 'r1',
        'outcome': {
          'status': 'refused',
          'code': 'TIMEOUT',
          'message': 'No answer from Touchque.',
          'retryable': true,
        },
      });
      final event = await ended;
      expect(event.requestId, 'r1');
      expect(
        event.outcome,
        isA<TouchqueRefused>().having((o) => o.retryable, 'retryable', isTrue),
      );
    });
  });

  group('stable error codes from the native SDKs', () {
    Matcher fails(String code) => throwsA(
      isA<TouchqueException>()
          .having((e) => e.code, 'code', code)
          .having((e) => e.featureRefusal, 'featureRefusal', isNull),
    );

    test('insecure_base_url: configure refuses the URL', () async {
      failures['configure'] = PlatformException(
        code: 'insecure_base_url',
        message: 'The Touchque baseUrl must start with https://.',
      );
      await expectLater(
        Touchque.instance.configure(baseUrl: 'http://touchque.example.com'),
        fails('insecure_base_url'),
      );
      expect(calls.single.arguments, {
        'baseUrl': 'http://touchque.example.com',
      });
    });

    test('tls_pin_mismatch: a pin failure, not a network error', () async {
      failures['enroll'] = PlatformException(
        code: 'tls_pin_mismatch',
        message: 'The server did not present a pinned key.',
      );
      await expectLater(
        Touchque.instance.enroll('tqe_x'),
        fails('tls_pin_mismatch'),
      );
    });

    test('offline_not_ready: no usable offline key', () async {
      for (final method in ['offlineCode', 'startOfflineCodes']) {
        failures[method] = PlatformException(
          code: 'offline_not_ready',
          message: 'Offline codes are not ready on this phone.',
        );
      }
      await expectLater(
        Touchque.instance.offlineCode(),
        fails('offline_not_ready'),
      );
      await expectLater(
        Touchque.instance.startOfflineCodes(),
        fails('offline_not_ready'),
      );
    });

    for (final code in [
      'offline_qr_invalid',
      'not_for_this_phone',
      'offline_keys_renewed',
      'offline_not_ready',
    ]) {
      test('$code: opening an offline QR', () async {
        failures['openOfflineQR'] = PlatformException(
          code: code,
          message: 'This QR cannot be used here.',
        );
        await expectLater(
          Touchque.instance.openOfflineQR('TQ2:...'),
          fails(code),
        );
      });
    }

    test('the code to type for an offline QR fails the same way', () async {
      failures['offlineQRCode'] = PlatformException(
        code: 'offline_keys_renewed',
        message: 'Scan a new code.',
      );
      await expectLater(
        Touchque.instance.offlineQRCode('c1', pick: '42'),
        fails('offline_keys_renewed'),
      );
      expect(calls.single.arguments, {'challengeId': 'c1', 'pick': '42'});
    });
  });
}
