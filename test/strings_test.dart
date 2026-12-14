import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gate_captcha_flutter/gate_captcha_flutter.dart';

class _FakeTransport implements GateCaptchaOneTapTransport {
  @override
  Future<OneTapSession> startCheck() async =>
      const OneTapSession(sessionId: 's', salt: 'salt', bits: 1, expiresInSeconds: 900);

  @override
  Future<OneTapResult> check({required String sessionId, required String nonce, required OneTapSignals signals}) async =>
      throw const GateCaptchaException('Too many requests.', code: 'CAP_1007');

  @override
  Future<PuzzleChallenge> fetchChallenge() => throw UnimplementedError();

  @override
  Future<PuzzleVerifyResult> verify({required String challengeId, required double offsetX, required List<DragPoint> dragTrail}) =>
      throw UnimplementedError();
}

void main() {
  test('picks the built-in language from any common tag', () {
    expect(GateCaptchaStrings.of('th').language, 'th');
    expect(GateCaptchaStrings.of('th-TH').language, 'th');
    expect(GateCaptchaStrings.of('vi_VN').language, 'vi');
    expect(GateCaptchaStrings.of('zh').language, 'zh');
    expect(GateCaptchaStrings.of('zh-CN').language, 'zh');
    expect(GateCaptchaStrings.of('zh-Hans-SG').language, 'zh');
    expect(GateCaptchaStrings.of('zh-TW').language, 'zh-Hant');
    expect(GateCaptchaStrings.of('zh_HK').language, 'zh-Hant');
    expect(GateCaptchaStrings.of('zh-Hant').language, 'zh-Hant');
    expect(GateCaptchaStrings.of('fr').language, 'en');
    expect(GateCaptchaStrings.of(null).language, 'en');
    expect(GateCaptchaStrings.forLocale(const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant')).language, 'zh-Hant');
  });

  test('every language fills every text', () {
    for (final s in GateCaptchaStrings.builtIn.values) {
      for (final text in [
        s.checkboxLabel, s.checking, s.verified, s.checkFailed, s.puzzleTitle, s.puzzleMessage, s.slideHint,
        s.puzzleSolved, s.puzzleFailed, s.loading, s.loadError, s.retry, s.close, s.sliderLabel, s.offline,
        s.tooManyAttempts, s.unavailable, s.expired,
      ]) {
        expect(text.trim(), isNotEmpty, reason: s.language);
      }
    }
  });

  test('turns API error codes into words people understand', () {
    const s = GateCaptchaStrings.en;
    expect(s.messageFor(null), s.offline);
    expect(s.messageFor('CAP_1007'), s.tooManyAttempts);
    expect(s.messageFor('CAP_2001'), s.expired);
    expect(s.messageFor('CAP_1010'), '${s.unavailable} (CAP_1010)');
    expect(GateCaptchaStrings.th.copyWith(checkboxLabel: 'X').checkboxLabel, 'X');
  });

  testWidgets('the checkbox follows the app language', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Localizations.override(
          context: context,
          locale: const Locale('vi'),
          child: Scaffold(body: GateCaptchaCheckbox(transport: _FakeTransport(), onVerified: (_) {})),
        ),
      ),
    ));
    await tester.pump();
    expect(find.text('Tôi là người thật'), findsOneWidget);
  });

  testWidgets('a forced language wins, and errors are shown in it', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: GateCaptchaCheckbox(transport: _FakeTransport(), language: 'th', onVerified: (_) {})),
    ));
    expect(find.text('ฉันเป็นมนุษย์'), findsOneWidget);
    await tester.tap(find.byType(InkWell));
    // The proof-of-work runs on another isolate, so wait in real time.
    final message = find.text(GateCaptchaStrings.th.tooManyAttempts);
    for (var i = 0; i < 50 && message.evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(message, findsOneWidget);
  });
}
