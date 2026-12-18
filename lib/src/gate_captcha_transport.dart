import 'models.dart';

/// How the widget actually fetches/submits a challenge. The default
/// implementation ([GateCaptchaClient]) talks to GateCaptcha directly over
/// HTTP - fine when the device can reach the service directly. A host app
/// whose backend calls are proxied through its own API (e.g. because
/// GateCaptcha itself isn't internet-reachable, only that app's backend is)
/// supplies its own implementation instead, routing these two calls however
/// it already talks to its backend.
abstract class GateCaptchaTransport {
  Future<PuzzleChallenge> fetchChallenge();

  Future<PuzzleVerifyResult> verify({
    required String challengeId,
    required double offsetX,
    required List<DragPoint> dragTrail,
  });
}

/// A transport that can answer the tap puzzles (Tap in order and Win the
/// line) with `{ "clicks": [...] }` on the same verify call. [GateCaptchaClient]
/// implements it. A custom transport without it should ask its backend for
/// `supports: ['slide']` only, since the widget can't send a tap answer.
abstract class GateCaptchaTapTransport implements GateCaptchaTransport {
  Future<PuzzleVerifyResult> verifyTaps({
    required String challengeId,
    required List<TapPoint> taps,
  });
}

/// A transport that can also run one-tap checks (`POST /v1/check/start` and
/// `POST /v1/check/{sessionId}`). [GateCaptchaClient] implements it; a host
/// app with its own transport adds these two calls to use one tap.
abstract class GateCaptchaOneTapTransport implements GateCaptchaTransport {
  Future<OneTapSession> startCheck();

  Future<OneTapResult> check({
    required String sessionId,
    required String nonce,
    required OneTapSignals signals,
  });
}

/// A transport that can swap a puzzle for the accessible check, for people
/// who can't do the puzzle ("Can't do this puzzle?"): no puzzle, a few seconds
/// of background work instead (`POST /v1/challenge/{challengeId}/alternative`,
/// then answered with [check]). [GateCaptchaClient] implements it; with any
/// other transport the link is simply not shown.
abstract class GateCaptchaAccessibleTransport implements GateCaptchaOneTapTransport {
  Future<OneTapSession> startAccessible(String challengeId);
}

/// Something that can read the key's branding (`GET /v1/branding/{captchaId}`).
/// [GateCaptchaClient] implements it; a custom transport may too. Without it
/// the widgets use GateCaptcha's own look.
abstract class GateCaptchaBrandingSource {
  /// Never throws: anything that goes wrong means [GateCaptchaBranding.none].
  Future<GateCaptchaBranding> fetchBranding();
}
