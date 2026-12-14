import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gate_captcha_flutter/gate_captcha_flutter.dart';

const _pngBase64 = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==';

/// A one-tap transport that also serves branding. Checks never finish, so the
/// test only looks at how the box is drawn.
class _BrandedTransport implements GateCaptchaOneTapTransport, GateCaptchaBrandingSource {
  final GateCaptchaBranding branding;
  _BrandedTransport(this.branding);

  @override
  Future<GateCaptchaBranding> fetchBranding() async => branding;

  @override
  Future<OneTapSession> startCheck() => Completer<OneTapSession>().future;

  @override
  Future<OneTapResult> check({required String sessionId, required String nonce, required OneTapSignals signals}) =>
      Completer<OneTapResult>().future;

  @override
  Future<PuzzleChallenge> fetchChallenge() => Completer<PuzzleChallenge>().future;

  @override
  Future<PuzzleVerifyResult> verify(
          {required String challengeId, required double offsetX, required List<DragPoint> dragTrail}) =>
      Completer<PuzzleVerifyResult>().future;
}

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: Center(child: SizedBox(width: 320, child: child))));

void main() {
  test('reads the API branding and drops anything malformed', () {
    final b = GateCaptchaBranding.fromJson({
      'accentColor': '#e16969',
      'accentInk': '#151922',
      'logo': 'data:image/png;base64,$_pngBase64',
      'hideGateCaptchaLabel': true,
      'privacyUrl': 'https://example.com/privacy',
      'termsUrl': 'javascript:alert(1)',
    });
    expect(b.accentColor, const Color(0xFFE16969));
    expect(b.accentInk, const Color(0xFF151922));
    expect(b.logo, base64Decode(_pngBase64));
    expect(b.hideGateCaptchaLabel, isTrue);
    expect(b.privacyUrl, Uri.parse('https://example.com/privacy'));
    expect(b.termsUrl, isNull);

    final bad = GateCaptchaBranding.fromJson({'accentColor': 'red', 'logo': 'data:image/svg+xml;base64,PHN2Zz4='});
    expect(bad.accentColor, isNull);
    expect(bad.logo, isNull);
  });

  test('withAccent changes only the accent', () {
    const base = GateCaptchaTheme();
    final themed = base.withAccent(const Color(0xFFE16969));
    expect(themed.trackFill, const Color(0xFFE16969));
    expect(themed.handleColor, base.handleColor);
    expect(themed.borderRadius, base.borderRadius);
  });

  testWidgets('default look without branding', (tester) async {
    await tester.pumpWidget(_app(GateCaptchaCheckbox(
      transport: _BrandedTransport(GateCaptchaBranding.none),
      language: 'en',
      onVerified: (_) {},
    )));
    await tester.pump();
    expect(find.text('GateCaptcha'), findsOneWidget);
    expect(find.byIcon(Icons.shield_outlined), findsOneWidget);
  });

  testWidgets('logo, hidden label and links from the key branding', (tester) async {
    final opened = <Uri>[];
    await tester.pumpWidget(_app(GateCaptchaCheckbox(
      transport: _BrandedTransport(GateCaptchaBranding(
        accentColor: const Color(0xFFE16969),
        logo: base64Decode(_pngBase64),
        hideGateCaptchaLabel: true,
        privacyUrl: Uri.parse('https://example.com/privacy'),
        termsUrl: Uri.parse('https://example.com/terms'),
      )),
      language: 'en',
      onVerified: (_) {},
      onOpenLink: opened.add,
    )));
    await tester.pump();

    expect(find.text('GateCaptcha'), findsNothing);
    expect(find.byType(Image), findsOneWidget);
    expect(find.byIcon(Icons.shield_outlined), findsNothing);

    await tester.tap(find.text('Terms'));
    expect(opened, [Uri.parse('https://example.com/terms')]);
    expect(find.text('Privacy'), findsOneWidget);
  });

  testWidgets('links stay hidden when the app cannot open them', (tester) async {
    await tester.pumpWidget(_app(GateCaptchaCheckbox(
      transport: _BrandedTransport(GateCaptchaBranding(privacyUrl: Uri.parse('https://example.com/privacy'))),
      language: 'en',
      onVerified: (_) {},
    )));
    await tester.pump();
    expect(find.text('Privacy'), findsNothing);
    expect(find.text('GateCaptcha'), findsOneWidget);
  });
}
