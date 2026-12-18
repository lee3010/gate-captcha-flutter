import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gate_captcha_flutter/gate_captcha_flutter.dart';

final _png =
    base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');
final _b64 = base64Encode(_png);

PuzzleChallenge _tap(String id, String type, int count) => PuzzleChallenge.fromJson({
      'challengeId': id,
      'type': type,
      'canvasWidth': 320,
      'canvasHeight': 160,
      'backgroundImageBase64': _b64,
      'promptImageBase64': _b64,
      'promptWidth': type == 'line' ? 28 : 96,
      'promptHeight': 28,
      'clickCount': count,
      'expiresInSeconds': 120,
    });

/// A GateCaptcha that serves tap puzzles and records the taps it was sent.
class _TapTransport implements GateCaptchaTapTransport {
  final bool pass;
  List<TapPoint>? taps;
  int fetched = 0;

  _TapTransport({this.pass = true});

  @override
  Future<PuzzleChallenge> fetchChallenge() async {
    fetched++;
    return _tap('next', 'click', 3);
  }

  @override
  Future<PuzzleVerifyResult> verify(
          {required String challengeId, required double offsetX, required List<DragPoint> dragTrail}) async =>
      throw UnimplementedError();

  @override
  Future<PuzzleVerifyResult> verifyTaps({required String challengeId, required List<TapPoint> taps}) async {
    this.taps = taps;
    return PuzzleVerifyResult(success: pass, captchaToken: pass ? 'tapped' : null);
  }
}

/// An app's own transport from before the tap puzzles.
class _SlideOnlyTransport implements GateCaptchaTransport {
  @override
  Future<PuzzleChallenge> fetchChallenge() async => _tap('x', 'line', 1);

  @override
  Future<PuzzleVerifyResult> verify(
          {required String challengeId, required double offsetX, required List<DragPoint> dragTrail}) async =>
      throw UnimplementedError();
}

Widget _app(GateCaptchaTransport transport, PuzzleChallenge first, ValueChanged<String> onVerified) => MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 320,
            child: GateCaptchaWidget(
              transport: transport,
              initialChallenge: first,
              language: 'en',
              onVerified: onVerified,
            ),
          ),
        ),
      ),
    );

void main() {
  test('reads tap puzzles and still reads slide puzzles', () {
    final line = _tap('l', 'line', 1);
    expect(line.isTap, isTrue);
    expect(line.clickCount, 1);
    expect(line.promptImage, isNotNull);
    expect(line.pieceImage, isEmpty);

    final slide = PuzzleChallenge.fromJson({
      'challengeId': 's',
      'canvasWidth': 320,
      'canvasHeight': 160,
      'backgroundImageBase64': _b64,
      'pieceImageBase64': _b64,
      'pieceY': 20,
      'pieceWidth': 60,
      'pieceHeight': 60,
    });
    expect(slide.type, 'slide');
    expect(slide.isTap, isFalse);
    expect(gateCaptchaPuzzleTypes, ['slide', 'click', 'line', 'rotate']);
  });

  testWidgets('Win the line: one tap is sent in canvas pixels', (tester) async {
    final transport = _TapTransport();
    String? token;
    await tester.pumpWidget(_app(transport, _tap('l1', 'line', 1), (t) => token = t));

    expect(find.text('You are'), findsOneWidget);
    expect(find.text('Tap the square that wins.'), findsOneWidget);

    // The picture is 320 wide in a 320 widget, so display and canvas pixels match.
    final picture = tester.getTopLeft(find.byType(GestureDetector).first);
    await tester.tapAt(picture + const Offset(200, 80));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 400));

    expect(transport.taps, hasLength(1));
    expect(transport.taps!.single.x, closeTo(200, 1));
    expect(transport.taps!.single.y, closeTo(80, 1));
    expect(token, 'tapped');
  });

  testWidgets('Tap in order: numbered markers, answer sent after the last tap', (tester) async {
    final transport = _TapTransport(pass: false);
    await tester.pumpWidget(_app(transport, _tap('c1', 'click', 3), (_) {}));
    expect(find.text('Tap the icons in this order:'), findsOneWidget);

    final picture = tester.getTopLeft(find.byType(GestureDetector).first);
    await tester.tapAt(picture + const Offset(40, 40));
    await tester.pump();
    await tester.tapAt(picture + const Offset(120, 60));
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(transport.taps, isNull);

    await tester.tapAt(picture + const Offset(260, 120));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));
    expect(transport.taps, hasLength(3));
    expect(transport.taps![1].t, greaterThanOrEqualTo(transport.taps![0].t));

    // A wrong answer shows the banner and loads a fresh puzzle without markers.
    expect(find.text('Not quite - try again'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(transport.fetched, 1);
    expect(find.text('1'), findsNothing);
  });

  testWidgets('a transport that cannot send taps says so instead of breaking', (tester) async {
    await tester.pumpWidget(_app(_SlideOnlyTransport(), _tap('l', 'line', 1), (_) {}));
    expect(find.textContaining('unsupported_puzzle'), findsOneWidget);
  });
}
