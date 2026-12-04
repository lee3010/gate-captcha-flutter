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
