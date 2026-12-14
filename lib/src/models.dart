import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show Color;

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

/// A key's branding, set in the GateCaptcha console (the key's Branding):
/// the customer's accent colour and logo, whether the GateCaptcha label
/// shows, and their privacy and terms links. [none] is GateCaptcha's own look.
class GateCaptchaBranding {
  final Color? accentColor;

  /// Black or white, whichever reads on [accentColor].
  final Color? accentInk;

  /// PNG, JPEG or WebP bytes, shown where the GateCaptcha shield is.
  final Uint8List? logo;
  final bool hideGateCaptchaLabel;
  final Uri? privacyUrl;
  final Uri? termsUrl;

  const GateCaptchaBranding({
    this.accentColor,
    this.accentInk,
    this.logo,
    this.hideGateCaptchaLabel = false,
    this.privacyUrl,
    this.termsUrl,
  });

  static const none = GateCaptchaBranding();

  /// Reads the API's branding; anything malformed is left out rather than
  /// failing, so a widget always draws.
  factory GateCaptchaBranding.fromJson(Map<String, dynamic> json) => GateCaptchaBranding(
        accentColor: _color(json['accentColor']),
        accentInk: _color(json['accentInk']),
        logo: _logo(json['logo']),
        hideGateCaptchaLabel: json['hideGateCaptchaLabel'] == true,
        privacyUrl: _https(json['privacyUrl']),
        termsUrl: _https(json['termsUrl']),
      );

  static Color? _color(Object? value) {
    if (value is! String || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(value)) return null;
    return Color(0xFF000000 | int.parse(value.substring(1), radix: 16));
  }

  static Uint8List? _logo(Object? value) {
    if (value is! String) return null;
    final match = RegExp(r'^data:image/(png|jpeg|webp);base64,(.+)$').firstMatch(value);
    if (match == null) return null;
    try {
      return base64Decode(match.group(2)!);
    } on FormatException {
      return null;
    }
  }

  static Uri? _https(Object? value) {
    final uri = value is String ? Uri.tryParse(value) : null;
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty ? uri : null;
  }
}
