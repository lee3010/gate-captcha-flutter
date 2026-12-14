import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gate_captcha_flutter/gate_captcha_flutter.dart';

/// Answers every call with a one-tap session and remembers the headers it got.
class _RecordingAdapter implements HttpClientAdapter {
  final headers = <Map<String, dynamic>>[];

  @override
  Future<ResponseBody> fetch(
      RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    headers.add(options.headers);
    final body = jsonEncode({
      'isSuccess': true,
      'data': {'sessionId': 's', 'salt': 'abc', 'bits': 1, 'expiresInSeconds': 900},
    });
    return ResponseBody.fromString(body, 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('the action label is sent with every call', () async {
    final adapter = _RecordingAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'http://gc.test'))..httpClientAdapter = adapter;
    await GateCaptchaClient(
            captchaId: GateCaptchaTestKeys.alwaysPass, baseUrl: 'http://gc.test', action: 'login', dio: dio)
        .startCheck();

    expect(adapter.headers.single['X-Captcha-Action'], 'login');
    expect(adapter.headers.single['X-Captcha-Id'], 'gc-test-pass');
  });

  test('no action, no header', () async {
    final adapter = _RecordingAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'http://gc.test'))..httpClientAdapter = adapter;
    await GateCaptchaClient(captchaId: 'x', baseUrl: 'http://gc.test', dio: dio).startCheck();

    expect(adapter.headers.single.containsKey('X-Captcha-Action'), isFalse);
  });

  test('actions are short plain labels', () {
    expect(isValidGateCaptchaAction('payout_2'), isTrue);
    expect(isValidGateCaptchaAction('has space'), isFalse);
    expect(isValidGateCaptchaAction('a' * 33), isFalse);
    expect(GateCaptchaTestKeys.isTestKey('gc-test-fail'), isTrue);
  });
}
