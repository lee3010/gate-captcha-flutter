import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gate_captcha_flutter/gate_captcha_flutter.dart';

/// A GateCaptcha that asks for [attest] and remembers what each check sent.
class _Server implements HttpClientAdapter {
  final String? attest;
  final bool reset;
  final bodies = <Map<String, dynamic>>[];
  _Server({this.attest, this.reset = false});

  @override
  Future<ResponseBody> fetch(
      RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final Map<String, dynamic> data;
    if (options.path.endsWith('/start')) {
      data = {
        'sessionId': 's1',
        'salt': 'abc',
        'bits': 1,
        'expiresInSeconds': 900,
        if (attest != null) 'attest': attest,
        if (attest != null) 'attestRequestHash': 'hash-for-s1',
      };
    } else {
      bodies.add(Map<String, dynamic>.from(options.data as Map));
      data = {'passed': true, 'captchaToken': 't', 'attestReset': reset};
    }
    return ResponseBody.fromString(jsonEncode({'isSuccess': true, 'data': data}), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

class _FakeAttestor extends GateCaptchaAttestor {
  final calls = <String>[];
  int resets = 0;

  @override
  Future<Map<String, dynamic>> proof(String kind, String requestHash) async {
    calls.add('$kind:$requestHash');
    return {'kind': kind, 'token': 'proof-of-$requestHash'};
  }

  @override
  Future<void> reset() async => resets++;
}

GateCaptchaClient _client(_Server server, GateCaptchaAttestor attestor) => GateCaptchaClient(
    captchaId: 'k',
    baseUrl: 'http://gc.test',
    attestor: attestor,
    dio: Dio(BaseOptions(baseUrl: 'http://gc.test'))..httpClientAdapter = server);

Future<void> _tap(GateCaptchaClient c) async {
  final s = await c.startCheck();
  await c.check(sessionId: s.sessionId, nonce: '0', signals: const OneTapSignals());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the proof GateCaptcha asks for is made for that check and sent with it', () async {
    final server = _Server(attest: 'play_integrity');
    final attestor = _FakeAttestor();
    await _tap(_client(server, attestor));

    expect(attestor.calls, ['play_integrity:hash-for-s1']);
    expect(server.bodies.single['attestation'], {'kind': 'play_integrity', 'token': 'proof-of-hash-for-s1'});
  });

  test('no attestation asked, none made or sent', () async {
    final server = _Server();
    final attestor = _FakeAttestor();
    await _tap(_client(server, attestor));

    expect(attestor.calls, isEmpty);
    expect(server.bodies.single.containsKey('attestation'), isFalse);
  });

  test('attestReset makes the app forget its App Attest key', () async {
    final attestor = _FakeAttestor();
    await _tap(_client(_Server(attest: 'app_attest', reset: true), attestor));
    expect(attestor.resets, 1);
  });

  group('on a device', () {
    const channel = MethodChannel('gate_captcha_flutter/attestation');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    tearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      debugDefaultTargetPlatformOverride = null;
    });

    test('Android asks Play Integrity with the request hash as the nonce', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      MethodCall? seen;
      messenger.setMockMethodCallHandler(channel, (call) async {
        seen = call;
        return 'play-token';
      });
      final proof = await const GateCaptchaAttestor(cloudProjectNumber: 123).proof('play_integrity', 'h');
      expect(seen?.method, 'playIntegrity');
      expect(seen?.arguments, {'nonce': 'h', 'cloudProjectNumber': 123});
      expect(proof, {'kind': 'play_integrity', 'token': 'play-token'});
    });

    test('iOS passes App Attest through', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      messenger.setMockMethodCallHandler(
          channel, (call) async => {'kind': 'app_attest_assertion', 'token': 'a', 'keyId': 'k'});
      expect(await const GateCaptchaAttestor().proof('app_attest', 'h'),
          {'kind': 'app_attest_assertion', 'token': 'a', 'keyId': 'k'});
    });

    test('a device that cannot make proof says why instead of failing the check', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      messenger.setMockMethodCallHandler(
          channel, (call) async => throw PlatformException(code: 'unavailable', message: 'play_integrity_-2'));
      expect(await const GateCaptchaAttestor().proof('play_integrity', 'h'),
          {'kind': 'unavailable', 'error': 'play_integrity_-2'});
    });

    test('a slow device times out into no proof', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      messenger.setMockMethodCallHandler(channel, (call) => Future.delayed(const Duration(seconds: 2), () => 'late'));
      final proof = await const GateCaptchaAttestor(timeout: Duration(milliseconds: 50)).proof('play_integrity', 'h');
      expect(proof, {'kind': 'unavailable', 'error': 'timeout'});
    });

    test('asked for the other platform\'s proof, it sends none', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(await const GateCaptchaAttestor().proof('play_integrity', 'h'),
          {'kind': 'unavailable', 'error': 'wrong_platform'});
    });
  });
}
