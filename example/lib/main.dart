// Demo Shop for Flutter: a shop app that is its customers' approver.
//
// It talks to the demo backend in ../backend (the backend keeps your Touchque
// API key; the app never sees it). Give the app the backend's address when you
// build it:
//
//   flutter run --dart-define=DEMO_BACKEND_URL=https://demo-backend.example.com
//
// Add --dart-define=TOUCHQUE_URL=... only for a Touchque API other than
// https://api.touchque.com. See README.md.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
// Flutter 3.50 moves Material to package:material_ui; this import keeps the
// example building on every Flutter from 3.44 on.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:touchque_flutter/touchque_flutter.dart';

/// The Touchque API; empty means https://api.touchque.com.
const touchqueUrl = String.fromEnvironment('TOUCHQUE_URL');

/// The demo backend (backend/server.mjs).
const shopUrl = String.fromEnvironment('DEMO_BACKEND_URL');

void main() => runApp(const MaterialApp(home: DemoShop()));

/// The demo backend refused a call: `code` is its own (`not_signed_in`,
/// `sign_in_again`, `rate_limited`…) or Touchque's (`already_enrolled`…).
class ShopError implements Exception {
  const ShopError(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => message;
}

class DemoShop extends StatefulWidget {
  const DemoShop({super.key});

  @override
  State<DemoShop> createState() => _DemoShopState();
}

class _DemoShopState extends State<DemoShop> {
  final _touchque = Touchque.instance;
  final _email = TextEditingController(text: 'ada@example.com');
  String? _session;
  String _address = '12 Harbour Road, Bristol';
  String _status = '';

  @override
  void initState() {
    super.initState();
    if (shopUrl.isEmpty) {
      _status =
          'Set the demo backend: flutter run --dart-define=DEMO_BACKEND_URL=<its address>';
    }
    _run(() async {
      await _touchque.configure(
        baseUrl: touchqueUrl.isEmpty ? null : touchqueUrl,
        promptTitle: 'Approve: {title}',
      );
      // The drop-in screens: every request and "Was this you?" shows over the app, in the shop's colors.
      await _touchque.presentApprovals(
        const TouchqueTheme(accent: '#FF6A00', displayName: 'Demo Shop'),
      );
    });
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _show(String status) {
    if (mounted) setState(() => _status = status);
  }

  Future<void> _run(Future<void> Function() body) async {
    try {
      await body();
    } on TouchqueException catch (e) {
      // The Mobile SDK is not enabled for the Touchque workspace behind the backend's API key.
      _show(
        e.featureRefusal == null
            ? e.message
            : 'Approving in this app is not available yet (${e.code}).',
      );
    } on ShopError catch (e) {
      if (e.code == 'not_signed_in' || e.code == 'sign_in_again') {
        // The session expired, the backend restarted, or moving approvals needs a fresh sign-in.
        if (mounted) setState(() => _session = null);
      }
      _show(e.message);
    } catch (e) {
      _show('$e');
    }
  }

  /// The demo backend: https, or plain http in debug builds (a backend on your computer).
  Uri _shopAddress(String path) {
    final base = Uri.tryParse(shopUrl);
    final allowed =
        base != null &&
        base.host.isNotEmpty &&
        (base.scheme == 'https' || (kDebugMode && base.scheme == 'http'));
    if (!allowed) {
      throw const ShopError(
        'backend_url',
        'Set DEMO_BACKEND_URL to the demo backend: https, or http in debug builds.',
      );
    }
    return base.resolve(path);
  }

  Future<Map<String, dynamic>> _shop(
    String method,
    String path, [
    Map<String, Object?>? body,
  ]) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.openUrl(method, _shopAddress(path));
      request.headers.contentType = ContentType.json;
      if (_session != null) {
        request.headers.set('authorization', 'Bearer $_session');
      }
      if (body != null) request.write(jsonEncode(body));
      final response = await request.close().timeout(
        const Duration(seconds: 30),
      );
      final text = await response.transform(utf8.decoder).join();
      Map<String, dynamic> json;
      try {
        final value = text.isEmpty ? null : jsonDecode(text);
        json = value is Map<String, dynamic> ? value : {};
      } on FormatException {
        json = {};
      }
      if (response.statusCode < 300) return json;
      final code = json['code'] ?? json['error'];
      // Touchque refuses the backend's calls with these codes while the Mobile SDK is not enabled.
      if (response.statusCode == 403 &&
          code is String &&
          code.startsWith('feature_')) {
        throw TouchqueException(code, '${json['message'] ?? code}');
      }
      throw ShopError(
        code is String ? code : 'http_${response.statusCode}',
        '${json['message'] ?? json['error'] ?? 'The shop answered ${response.statusCode}.'}',
      );
    } finally {
      client.close();
    }
  }

  Future<void> _signIn() async {
    final r = await _shop('POST', '/demo/session', {'email': _email.text});
    if (mounted) setState(() => _session = r['session'] as String);
    _show('');
  }

  /// "Approve with this phone": the backend asks Touchque for a one-time
  /// enrollment token for this customer, and the SDK spends it.
  Future<void> _enable({bool replace = false}) async {
    final Map<String, dynamic> r;
    try {
      r = await _shop(
        'POST',
        '/demo/mobile/enroll',
        replace ? {'replace': true} : {},
      );
    } on ShopError catch (e) {
      if (e.code != 'already_enrolled' || replace) rethrow;
      // Another phone approves for this customer. Moving approvals here stops
      // that phone, so the customer decides. A production app also checks the
      // customer again (a fresh sign-in or a step-up) before it asks for replace.
      if (await _askReplace()) {
        await _enable(replace: true);
      } else {
        _show('Approvals stay on your other phone.');
      }
      return;
    }
    await _touchque.enroll(r['enrollmentToken'] as String);
    _show('Approvals are on for this phone.');
  }

  Future<bool> _askReplace() async {
    if (!mounted) return false;
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: const Text(
          'Another phone approves for you. Move approvals to this phone?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('moveApprovals'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Move here'),
          ),
        ],
      ),
    );
    return yes == true;
  }

  Future<void> _changeAddress() async {
    final next = '${Random().nextInt(90) + 10} Harbour Road, Bristol';
    final asked = await _shop('POST', '/demo/address', {'address': next});
    final requestId = asked['requestId'] as String;
    // Number matching: the number shows where the change was asked (here, in the shop); the phone asks for it.
    _show(
      asked['number'] == null
          ? 'Waiting for your approval…'
          : 'Waiting for your approval… Number: ${asked['number']}',
    );
    for (var i = 0; i < 90; i++) {
      final status =
          (await _shop('GET', '/demo/requests/$requestId'))['status'] as String;
      if (status != 'PENDING') {
        if (status == 'CONFIRMED' && mounted) setState(() => _address = next);
        _show(
          status == 'CONFIRMED'
              ? 'Delivery address updated.'
              : 'Address not changed (${status.toLowerCase()}).',
        );
        return;
      }
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    _show('No answer from the app yet.');
  }

  // A test hook of the native Android SDK, not part of touchque_flutter: in a
  // debug build it pretends a phone call is going on, to show Vishing Shield
  // on an emulator. Release builds never show the button, and the plugin
  // answers false outside debuggable builds.
  Future<void> _simulateCall(bool on) async {
    await const MethodChannel(
      'com.touchque/sdk',
    ).invokeMethod<Object?>('simulateCall', {'state': on ? 'active' : null});
    await _touchque.refreshState();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF7F0),
      appBar: AppBar(title: const Text('Demo Shop (Flutter)')),
      body: ValueListenableBuilder<TouchqueState>(
        valueListenable: _touchque.state,
        builder: (context, state, _) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (_session == null) ...[
              TextField(key: const Key('email'), controller: _email),
              FilledButton(
                key: const Key('signIn'),
                onPressed: () => _run(_signIn),
                child: const Text('Sign in'),
              ),
            ] else ...[
              Text('Signed in as ${_email.text}'),
              Text('Delivery address: $_address'),
              if (state.isEnrolled) ...[
                FilledButton(
                  key: const Key('changeAddress'),
                  onPressed: () => _run(_changeAddress),
                  child: const Text('Change delivery address'),
                ),
                OutlinedButton(
                  onPressed: () => _run(
                    () => _touchque.showOfflineCode(
                      const TouchqueTheme(accent: '#FF6A00'),
                    ),
                  ),
                  child: const Text('Show offline code'),
                ),
                if (kDebugMode && Platform.isAndroid)
                  OutlinedButton(
                    key: const Key('simulateCall'),
                    onPressed: () => _run(() => _simulateCall(!state.onCall)),
                    child: Text(
                      state.onCall ? 'End simulated call' : 'Simulate a call',
                    ),
                  ),
                TextButton(
                  onPressed: () => _run(() async {
                    await _touchque.unenroll();
                    if (mounted) setState(() => _session = null);
                  }),
                  child: const Text('Sign out'),
                ),
              ] else
                FilledButton(
                  key: const Key('enable'),
                  onPressed: () => _run(_enable),
                  child: const Text('Approve with this phone'),
                ),
            ],
            const SizedBox(height: 16),
            Text(_status, key: const Key('status')),
            const SizedBox(height: 8),
            Text(
              'Touchque ${state.version} · ${state.connectionState} · '
              '${state.enrollment == null ? 'not enrolled' : 'device ${state.enrollment!.deviceId.substring(0, 8)}, hardware key ${state.enrollment!.hardwareKey}'}'
              ' · ${state.requests.length} waiting',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
