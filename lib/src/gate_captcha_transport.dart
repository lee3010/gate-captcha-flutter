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
