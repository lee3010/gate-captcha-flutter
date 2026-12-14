import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gate_captcha_flutter/gate_captcha_flutter.dart';

/// A transport whose GateCaptcha is down.
class _DownTransport implements GateCaptchaOneTapTransport {
  @override
  Future<OneTapSession> startCheck() async => throw const GateCaptchaException('Connection refused', isOutage: true);

  @override
  Future<OneTapResult> check({required String sessionId, required String nonce, required OneTapSignals signals}) =>
      throw const GateCaptchaException('Connection refused', isOutage: true);

  @override
  Future<PuzzleChallenge> fetchChallenge() async => throw const GateCaptchaException('Connection refused', isOutage: true);

  @override
  Future<PuzzleVerifyResult> verify({required String challengeId, required double offsetX, required List<DragPoint> dragTrail}) =>
      throw UnimplementedError();
}

/// Taps the box and waits in real time until it settles (the work runs off the test clock).
Future<void> _tapAndWait(WidgetTester tester, Finder done) async {
  await tester.tap(find.byType(InkWell));
  for (var i = 0; i < 50 && done.evaluate().isEmpty; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 250));
  }
}

void main() {
  test('outage tokens are random and recognisable', () {
    final a = GateCaptchaOutage.newToken();
    final b = GateCaptchaOutage.newToken();
    expect(GateCaptchaOutage.isOutageToken(a), isTrue);
    expect(a, isNot(b));
    expect(GateCaptchaOutage.isOutageToken('hDu6YOsRrW'), isFalse);
  });

  test('an unreachable server is an outage; a refusal is not', () async {
    final unreachable = Dio(BaseOptions(baseUrl: 'http://gc.test'))..httpClientAdapter = _RefusedAdapter();
    final down = GateCaptchaClient(captchaId: 'x', baseUrl: 'http://gc.test', dio: unreachable);
    await expectLater(
      down.startCheck(),
      throwsA(isA<GateCaptchaException>().having((e) => e.isOutage, 'isOutage', isTrue)),
    );

    final dio = Dio(BaseOptions(baseUrl: 'http://gc.test'))
      ..httpClientAdapter = _StatusAdapter(429, '{"isSuccess":false,"errorCode":"CAP_1007","errorMessage":"Too many"}');
    final refused = GateCaptchaClient(captchaId: 'x', baseUrl: 'http://gc.test', dio: dio);
    await expectLater(
      refused.startCheck(),
      throwsA(isA<GateCaptchaException>().having((e) => e.isOutage, 'isOutage', isFalse).having((e) => e.code, 'code', 'CAP_1007')),
    );

    final failing = Dio(BaseOptions(baseUrl: 'http://gc.test'))..httpClientAdapter = _StatusAdapter(503, '{}');
    await expectLater(
      GateCaptchaClient(captchaId: 'x', baseUrl: 'http://gc.test', dio: failing).startCheck(),
      throwsA(isA<GateCaptchaException>().having((e) => e.isOutage, 'isOutage', isTrue)),
    );
  });

  testWidgets('a login screen lets people through during an outage', (tester) async {
    String? token;
    GateCaptchaException? reported;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: GateCaptchaCheckbox(
          transport: _DownTransport(),
          whenUnavailable: GateCaptchaOutagePolicy.letThrough,
          onUnavailable: (e) => reported = e,
          onVerified: (t) => token = t,
        ),
      ),
    ));
    await _tapAndWait(tester, find.text(GateCaptchaStrings.en.verified));
    expect(find.text(GateCaptchaStrings.en.verified), findsOneWidget);
    expect(GateCaptchaOutage.isOutageToken(token!), isTrue);
    expect(reported?.isOutage, isTrue);
  });

  testWidgets('a payout screen blocks during an outage', (tester) async {
    String? token;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: GateCaptchaCheckbox(transport: _DownTransport(), onVerified: (t) => token = t)),
    ));
    await _tapAndWait(tester, find.text(GateCaptchaStrings.en.checkFailed));
    expect(find.text(GateCaptchaStrings.en.checkFailed), findsOneWidget);
    expect(token, isNull);
  });
}

class _StatusAdapter implements HttpClientAdapter {
  final int status;
  final String body;
  _StatusAdapter(this.status, this.body);

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? requestStream, Future<void>? cancelFuture) async =>
      ResponseBody.fromString(body, status, headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      });

  @override
  void close({bool force = false}) {}
}

/// Behaves like a server that isn't there.
class _RefusedAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? requestStream, Future<void>? cancelFuture) =>
      throw const SocketException('Connection refused');

  @override
  void close({bool force = false}) {}
}
