import 'dart:math';

/// What a screen does when GateCaptcha itself can't be reached (down, timing
/// out, or failing on its side). Decide per screen, like Turnstile and
/// reCAPTCHA recommend: one key often protects both a login and a payout.
enum GateCaptchaOutagePolicy {
  /// "Fail closed": people see "verification is unavailable" and can't go on
  /// until GateCaptcha is back. For payouts, bank details and other money moves.
  block,

  /// "Fail open": the captcha steps aside and the app gets an outage token
  /// (see [GateCaptchaOutage]) instead of a real one. For logins and sign-ups,
  /// where locking out real people costs more than an unchecked few minutes.
  letThrough,
}

/// Outage tokens: what the SDK hands the app when it let someone through
/// because GateCaptcha was unreachable.
///
/// An outage token proves nothing. Send it to your server like any token;
/// your server tries GateCaptcha's `/v1/token/verify` itself and:
/// - gets an answer: GateCaptcha is up, so the outage token is refused
///   (`CAP_2004`) and a bot can't use "it's down" as a way around the check;
/// - gets no answer (timeout, connection error, 5xx): GateCaptcha really is
///   down, so your server applies the same policy as the screen.
class GateCaptchaOutage {
  GateCaptchaOutage._();

  static const String tokenPrefix = 'outage.';

  /// True for a token made during an outage rather than by GateCaptcha.
  static bool isOutageToken(String token) => token.startsWith(tokenPrefix);

  /// A new, random outage token.
  static String newToken() {
    final random = Random.secure();
    return tokenPrefix + List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }
}
