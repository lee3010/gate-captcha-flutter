import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gate_captcha_flutter/gate_captcha_flutter.dart';

final _b64 = base64Encode(
    base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=='));

final _rotate = PuzzleChallenge.fromJson({
  'challengeId': 'r1',
  'type': 'rotate',
  'canvasWidth': 160,
  'canvasHeight': 160,
  'backgroundImageBase64': _b64,
  'expiresInSeconds': 60,
});

class _Transport implements GateCaptchaTransport {
  double? offsetX;
  List<DragPoint>? trail;

  @override
  Future<PuzzleChallenge> fetchChallenge() async => _rotate;

  @override
  Future<PuzzleVerifyResult> verify(
      {required String challengeId, required double offsetX, required List<DragPoint> dragTrail}) async {
    this.offsetX = offsetX;
    trail = dragTrail;
    return const PuzzleVerifyResult(success: true, captchaToken: 'turned');
  }
}

void main() {
  test('rotate is asked for and read', () {
    expect(gateCaptchaPuzzleTypes, contains('rotate'));
    expect(_rotate.isRotate, isTrue);
    expect(_rotate.isTap, isFalse);
  });

  testWidgets('dragging the slider turns the picture and sends the turn in degrees', (tester) async {
    final transport = _Transport();
    String? token;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 320,
            child: GateCaptchaWidget(
                transport: transport, initialChallenge: _rotate, language: 'en', onVerified: (t) => token = t),
          ),
        ),
      ),
    ));
    await tester.pump();

    final handle = find.bySemanticsLabel(GateCaptchaStrings.en.sliderLabel);
    final gesture = await tester.startGesture(tester.getCenter(handle));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(14, 1));
      await tester.pump(const Duration(milliseconds: 16));
    }
    final turned = tester.widget<Transform>(find.byWidgetPredicate((w) => w is Transform && w.child is Image));
    expect(turned.transform.entry(0, 0), lessThan(0.9)); // turned away from where it started
    await gesture.up();
    await tester.pumpAndSettle();

    // 140 px of a 272 px track is about half a turn.
    expect(transport.offsetX, inInclusiveRange(150.0, 220.0));
    expect(transport.trail!.last.x, transport.offsetX);
    expect(token, 'turned');
  });
}
