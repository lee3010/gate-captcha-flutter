import 'dart:convert';
import 'dart:typed_data';

/// A single generated puzzle. All pixel fields (`pieceY`, `pieceWidth`,
/// `canvasWidth`, ...) are in the server's own canvas coordinate space - the
/// widget must report drag offsets back in that same space, not raw on-screen
/// pixels, since the host app may render this at any size.
class PuzzleChallenge {
  final String challengeId;
  final Uint8List backgroundImage;
  final Uint8List pieceImage;
  final int pieceY;
  final int pieceWidth;
  final int pieceHeight;
  final int canvasWidth;
  final int canvasHeight;

  const PuzzleChallenge({
    required this.challengeId,
    required this.backgroundImage,
    required this.pieceImage,
    required this.pieceY,
    required this.pieceWidth,
    required this.pieceHeight,
    required this.canvasWidth,
    required this.canvasHeight,
  });

  factory PuzzleChallenge.fromJson(Map<String, dynamic> json) => PuzzleChallenge(
        challengeId: json['challengeId'] as String,
        backgroundImage: base64Decode(json['backgroundImageBase64'] as String),
        pieceImage: base64Decode(json['pieceImageBase64'] as String),
        pieceY: json['pieceY'] as int,
        pieceWidth: json['pieceWidth'] as int,
        pieceHeight: json['pieceHeight'] as int,
        canvasWidth: json['canvasWidth'] as int,
        canvasHeight: json['canvasHeight'] as int,
      );
}

/// One sample of the drag gesture: horizontal offset and elapsed time (ms)
/// since the drag started, both in canvas space. Mirrors the server's
/// `DragPoint` DTO exactly.
class DragPoint {
  final double x;
  final double t;

  const DragPoint(this.x, this.t);

  Map<String, dynamic> toJson() => {'x': x, 't': t};
}

class PuzzleVerifyResult {
  final bool success;
  final String? captchaToken;

  const PuzzleVerifyResult({required this.success, this.captchaToken});
}

/// A one-tap check, started when the checkbox appears (or when the screen
/// opens, for the invisible flow). The device must find a `nonce` so that
/// SHA-256 of `"$salt:$nonce"` starts with [bits] zero bits before the check
/// is accepted - cheap for one phone, expensive for a bot farm.
class OneTapSession {
  final String sessionId;
  final String salt;
  final int bits;
  final int expiresInSeconds;

  const OneTapSession({
    required this.sessionId,
    required this.salt,
    required this.bits,
    required this.expiresInSeconds,
  });

  factory OneTapSession.fromJson(Map<String, dynamic> json) => OneTapSession(
        sessionId: json['sessionId'] as String,
        salt: json['salt'] as String,
        bits: json['bits'] as int,
        expiresInSeconds: json['expiresInSeconds'] as int? ?? 900,
      );
}

/// What the device reports with a one-tap check. Never anything personal:
/// timings, counts and the device's language and time zone only.
class OneTapSignals {
  /// Milliseconds from the checkbox appearing (or `prepare()`) to the tap.
  final int? shownToTapMs;

  /// Mouse or finger movements seen over the checkbox before the tap.
  final int? pointerMoves;

  /// True when the tap came from a finger rather than a mouse.
  final bool? hasTouch;
  final String? language;
  final String? timeZone;

  const OneTapSignals({
    this.shownToTapMs,
    this.pointerMoves,
    this.hasTouch,
    this.language,
    this.timeZone,
  });

  Map<String, dynamic> toJson() => {
        'shownToTapMs': shownToTapMs,
        'pointerMoves': pointerMoves,
        'hasTouch': hasTouch,
        'automation': false,
        'language': language,
        'timeZone': timeZone,
      };
}

/// The answer to a one-tap check: either a [captchaToken] (passed, no
/// puzzle) or a [challenge] the person must solve first.
class OneTapResult {
  final bool passed;
  final String? captchaToken;
  final PuzzleChallenge? challenge;

  const OneTapResult({required this.passed, this.captchaToken, this.challenge});
}
