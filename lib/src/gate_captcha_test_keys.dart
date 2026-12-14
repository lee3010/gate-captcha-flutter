/// Public test keys for automated tests and local development. They work on
/// every GateCaptcha server with no account, from any app, and are never
/// counted or logged. Never ship them in a release build.
///
/// ```dart
/// GateCaptchaCheckbox(captchaId: GateCaptchaTestKeys.alwaysPass, ...)
/// ```
abstract final class GateCaptchaTestKeys {
  /// One tap passes at once; a puzzle accepts any answer.
  static const alwaysPass = 'gc-test-pass';

  /// One tap always asks for the puzzle, and every answer fails.
  static const alwaysFail = 'gc-test-fail';

  /// One tap always asks for the puzzle; any answer passes.
  static const alwaysPuzzle = 'gc-test-puzzle';

  /// Server-side secrets (for your backend's tests, never in the app):
  /// every token is valid ...
  static const secretPass = 'gc-test-secret-pass';

  /// ... every token is invalid ...
  static const secretFail = 'gc-test-secret-fail';

  /// ... or every token has already been used.
  static const secretSpent = 'gc-test-secret-spent';

  static bool isTestKey(String captchaId) =>
      captchaId == alwaysPass || captchaId == alwaysFail || captchaId == alwaysPuzzle;
}
