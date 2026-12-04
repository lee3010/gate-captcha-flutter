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
