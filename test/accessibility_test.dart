import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gate_captcha_flutter/gate_captcha_flutter.dart';

final _png =
    base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');

PuzzleChallenge _puzzle(String id) => PuzzleChallenge(
      challengeId: id,
      backgroundImage: _png,
      pieceImage: _png,
      pieceY: 10,
      pieceWidth: 60,
      pieceHeight: 60,
      canvasWidth: 320,
      canvasHeight: 160,
    );

/// A GateCaptcha that offers the accessible check and records what it was asked.
class _FakeTransport implements GateCaptchaAccessibleTransport {
  final bool allowAccessible;
  String? swappedPuzzle;
  List<DragPoint>? lastTrail;

  _FakeTransport({this.allowAccessible = true});

  @override
  Future<PuzzleChallenge> fetchChallenge() async => _puzzle('p2');

  @override
  Future<PuzzleVerifyResult> verify(
      {required String challengeId, required double offsetX, required List<DragPoint> dragTrail}) async {
    lastTrail = dragTrail;
    return const PuzzleVerifyResult(success: true, captchaToken: 'slid');
  }

  @override
  Future<OneTapSession> startAccessible(String challengeId) async {
    if (!allowAccessible) throw const GateCaptchaException('not allowed', code: 'CAP_2007');
    swappedPuzzle = challengeId;
    return const OneTapSession(sessionId: 's1', salt: 'abc', bits: 1, expiresInSeconds: 900);
  }

  @override
  Future<OneTapSession> startCheck() async => throw UnimplementedError();

  @override
  Future<OneTapResult> check(
          {required String sessionId, required String nonce, required OneTapSignals signals}) async =>
      const OneTapResult(passed: true, captchaToken: 'accessible-token');
}

Widget _app(_FakeTransport transport, ValueChanged<String> onVerified) => MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 320,
            child: GateCaptchaWidget(transport: transport, initialChallenge: _puzzle('p1'), onVerified: onVerified),
          ),
        ),
      ),
    );

void main() {
  testWidgets('"Can\'t do this puzzle?" swaps the puzzle for the accessible check', (tester) async {
    final transport = _FakeTransport();
    String? token;
    await tester.pumpWidget(_app(transport, (t) => token = t));

    await tester.tap(find.text("Can't do this puzzle?"));
    for (var i = 0; i < 40 && token == null; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }

    expect(transport.swappedPuzzle, 'p1');
    expect(token, 'accessible-token');
  });

  testWidgets('a key that asks everyone to do the puzzle hides the link', (tester) async {
    final transport = _FakeTransport(allowAccessible: false);
    await tester.pumpWidget(_app(transport, (_) {}));

    await tester.tap(find.text("Can't do this puzzle?"));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }

    expect(find.text('This app asks everyone to do the puzzle.'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text("Can't do this puzzle?"), findsNothing);
  });

  testWidgets('the slider works with the arrow keys and Enter', (tester) async {
    final transport = _FakeTransport();
    String? token;
    await tester.pumpWidget(_app(transport, (t) => token = t));

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump(const Duration(milliseconds: 40 + 13 * 1));
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 400));

    expect(transport.lastTrail, hasLength(7));
    expect(token, 'slid');
  });

  testWidgets('screen readers can move the slider', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(_FakeTransport(), (_) {}));

    final slider = find.bySemanticsLabel('Puzzle slider');
    expect(
        tester.getSemantics(slider),
        matchesSemantics(
          label: 'Puzzle slider',
          value: '0%',
          increasedValue: '2%',
          decreasedValue: '0%',
          isSlider: true,
          isFocusable: true,
          hasIncreaseAction: true,
          hasDecreaseAction: true,
        ));
    handle.dispose();
  });
}
