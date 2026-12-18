import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show Color;

/// The puzzle types this SDK can draw, sent as `supports` when asking for a
/// challenge. A custom transport that asks its own backend for challenges
/// should pass these along so the key's puzzle mix works in the app.
const List<String> gateCaptchaPuzzleTypes = ['slide', 'click', 'line', 'rotate'];

/// A single generated puzzle. All pixel fields (`pieceY`, `pieceWidth`,
/// `canvasWidth`, ...) are in the server's own canvas coordinate space - the
/// widget must report drag offsets back in that same space, not raw on-screen
/// pixels, since the host app may render this at any size.
///
/// [type] is `slide` (drag the piece; the piece fields are set), `click` (tap
/// the icons in the order shown in [promptImage]) or `line` (Win the line:
/// [promptImage] is the player's piece; tap the square that wins). The tap
/// types are answered with [TapPoint]s, [clickCount] of them.
class PuzzleChallenge {
  final String challengeId;
  final String type;
  final Uint8List backgroundImage;
  final Uint8List pieceImage;
  final int pieceY;
  final int pieceWidth;
  final int pieceHeight;
  final int canvasWidth;
  final int canvasHeight;

  /// Tap types only: the strip of icons to tap in order (`click`) or the
  /// player's piece (`line`), and its size in canvas pixels.
  final Uint8List? promptImage;
  final int promptWidth;
  final int promptHeight;

  /// Tap types only: how many taps answer the puzzle.
  final int clickCount;

  const PuzzleChallenge({
    required this.challengeId,
    required this.backgroundImage,
    required this.pieceImage,
    required this.pieceY,
    required this.pieceWidth,
    required this.pieceHeight,
    required this.canvasWidth,
    required this.canvasHeight,
    this.type = 'slide',
    this.promptImage,
    this.promptWidth = 0,
    this.promptHeight = 0,
    this.clickCount = 0,
  });

  /// Answered by tapping the picture rather than dragging a piece.
  bool get isTap => type == 'click' || type == 'line';

  /// Rotate: turn the round picture upright with the slider. The answer
  /// sent is the turn in degrees (0-360).
  bool get isRotate => type == 'rotate';

  factory PuzzleChallenge.fromJson(Map<String, dynamic> json) {
    final piece = json['pieceImageBase64'] as String?;
    final prompt = json['promptImageBase64'] as String?;
    return PuzzleChallenge(
      challengeId: json['challengeId'] as String,
      type: json['type'] as String? ?? 'slide',
      backgroundImage: base64Decode(json['backgroundImageBase64'] as String),
      pieceImage: piece == null ? Uint8List(0) : base64Decode(piece),
      pieceY: json['pieceY'] as int? ?? 0,
      pieceWidth: json['pieceWidth'] as int? ?? 0,
      pieceHeight: json['pieceHeight'] as int? ?? 0,
      canvasWidth: json['canvasWidth'] as int,
      canvasHeight: json['canvasHeight'] as int,
      promptImage: prompt == null ? null : base64Decode(prompt),
      promptWidth: json['promptWidth'] as int? ?? 0,
      promptHeight: json['promptHeight'] as int? ?? 0,
      clickCount: json['clickCount'] as int? ?? 0,
    );
  }
}

/// One tap on a tap-type puzzle: where (canvas pixels) and when (ms since the
/// puzzle appeared). Mirrors the server's `ClickPoint` DTO.
class TapPoint {
  final double x;
  final double y;
  final double t;

  const TapPoint(this.x, this.y, this.t);

  Map<String, dynamic> toJson() => {'x': x, 'y': y, 't': t};
}

/// One sample of the drag gesture: horizontal offset and elapsed time (ms)
/// since the drag started, both in canvas space. Mirrors the server's
/// `DragPoint` DTO exactly.
class DragPoint {
  final double x;
  final double t;

  /// Pixels up or down from where the drag started (a hand wobbles; a
  /// script slides along a flat line). Null for keyboard moves.
  final double? y;

  const DragPoint(this.x, this.t, [this.y]);

  Map<String, dynamic> toJson() => {'x': x, 't': t, if (y != null) 'y': y};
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

  /// The app attestation GateCaptcha wants with this check
  /// (`play_integrity` or `app_attest`), or null when the key doesn't use it.
  final String? attest;

  /// What the attestation must be bound to (the Play Integrity nonce, or the
  /// text App Attest hashes as its client data).
  final String? attestRequestHash;

  const OneTapSession({
    required this.sessionId,
    required this.salt,
    required this.bits,
    required this.expiresInSeconds,
    this.attest,
    this.attestRequestHash,
  });

  factory OneTapSession.fromJson(Map<String, dynamic> json) => OneTapSession(
        sessionId: json['sessionId'] as String,
        salt: json['salt'] as String,
        bits: json['bits'] as int,
        expiresInSeconds: json['expiresInSeconds'] as int? ?? 900,
        attest: json['attest'] as String?,
        attestRequestHash: json['attestRequestHash'] as String?,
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
