# Changelog

## 0.8.0

- The Rotate challenge: turn the round picture upright with the slider. Keys whose
  challenges include Rotate now show it in the app; `gateCaptchaPuzzleTypes` includes
  `rotate`, and the answer is sent as the turn in degrees.
- `PuzzleChallenge.isRotate`; new string `rotateInstruction` in all five languages
  (optional in the `GateCaptchaStrings` constructor).

## 0.7.1

- The slider drag sends its vertical wobble (`DragPoint.y`), which GateCaptcha uses to
  tell a hand from a script. Keyboard moves send none, as before.

## 0.7.0

- App attestation, like Firebase App Check: when the key's App attestation is on,
  `GateCaptchaClient` sends a Play Integrity token (Android, classic request with the
  check's hash as nonce) or an App Attest attestation/assertion (iOS 14+) with the
  one-tap check. The proof is started as soon as the check starts, so the tap doesn't
  wait for it, and a device that can't make one sends `unavailable` instead of failing.
- The package is now a Flutter plugin (Kotlin and Swift code for attestation). Other
  platforms are unchanged.
- `GateCaptchaAttestor` (`cloudProjectNumber` for apps from outside Google Play,
  `timeout`), `GateCaptchaClient.attestor`, `OneTapSession.attest` and
  `attestRequestHash`.

## 0.6.0

- The tap puzzles: Tap in order and Win the line (a three-in-a-row board; tap the square
  that wins). Keys set to an adaptive mix or a single tap puzzle now show it in the app
  instead of falling back to the slide puzzle.
- `GateCaptchaClient` now asks for `supports: gateCaptchaPuzzleTypes` (`slide`, `click`,
  `line`) and implements the new `GateCaptchaTapTransport` (`verifyTaps`).
- `PuzzleChallenge` gains `type`, `isTap`, `promptImage`, `promptWidth`, `promptHeight`,
  `clickCount`; `TapPoint` is a tap answer. Existing constructor calls still work.
- `onChallenge` on `GateCaptchaWidget`; the puzzle dialog hides the slide instruction while
  a tap puzzle is shown.
- New strings `clickInstruction`, `lineYouAre`, `lineInstruction`, `tapPictureLabel` in all
  five languages (optional in the `GateCaptchaStrings` constructor).
- A custom transport without `GateCaptchaTapTransport` that is sent a tap puzzle shows
  "unavailable (unsupported_puzzle)" instead of failing.

## 0.5.0

- Branding from the GateCaptcha console: the key's accent colour (unless the app passes
  its own `theme:`), logo, hidden GateCaptcha label and privacy/terms links.
- `GateCaptchaBranding`, `GateCaptchaBrandingSource` (implemented by `GateCaptchaClient`),
  `GateCaptchaTheme.withAccent`, `GateCaptchaOneTap.branding` / `loadBranding()`.
- `onOpenLink` on `GateCaptchaCheckbox`: the links show only when it is given.
- New strings `privacy` and `terms` in all five languages (optional in the
  `GateCaptchaStrings` constructor).

## 0.4.0

- Accessibility: "Can't do this puzzle?" under the puzzle swaps it for the
  accessible check (a few seconds of background work, no puzzle). Its tokens
  say `accessible`. New `GateCaptchaAccessibleTransport`, implemented by
  `GateCaptchaClient`; custom transports without it simply don't show the link.
- The slider works with a keyboard (arrow keys, Shift for bigger steps,
  Enter) and with screen readers (swipe up/down, double tap to submit).
- New strings `altLink`, `altChecking`, `altNotAllowed` in all five languages
  (optional in the `GateCaptchaStrings` constructor).

## 0.3.0

- `action` on every widget and on `GateCaptchaClient`: a label for the screen
  (`login`, `payout`...). It travels with the token; your server can require it
  with `expectedAction` so a token can't be reused on another screen.
- `GateCaptchaTestKeys`: public test keys and secrets for automated tests.
- `isValidGateCaptchaAction`.

## 0.2.0

- One tap: `GateCaptchaCheckbox`, a checkbox most people pass without a puzzle;
  risky visitors get the slide puzzle in a dialog.
- Invisible mode: `GateCaptchaOneTap` with `prepare()` and `verify(context)`
  for screens that have their own submit button.
- Proof-of-work solved off the UI thread while the screen is open.
- Built-in languages: English, Simplified Chinese, Traditional Chinese, Thai,
  Vietnamese. Follows the app's locale; `language` and `strings` to override.
- Translated messages per API error code; `GateCaptchaException.code`.
- Outage policy per screen: `whenUnavailable: block | letThrough`, outage
  tokens, `onUnavailable`; 5 s connect timeout.
- `X-Captcha-Device` header (`deviceId`), and the SDK only asks for puzzles it
  can draw (slide).
- Slider hint text and screen-reader labels.
- Needs Flutter 3.22 or newer.

## 0.1.0

- Slide puzzle widget (`GateCaptchaWidget`), HTTP client and custom transports.
