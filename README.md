# gate_captcha_flutter

Flutter SDK for **GateCaptcha**: a one-tap "I'm human" checkbox that most people pass
without a puzzle, an invisible check for your own buttons, and a puzzle for visitors who
look risky: the slide puzzle, Tap in order, Win the line or Rotate, as the key's puzzle mix says.

The SDK needs a GateCaptcha server and a **captcha id** from the GateCaptcha console. It
does nothing on its own. Websites use the web SDK instead (`/v1/gatecaptcha.js`, served by
the GateCaptcha server).

## Install

```yaml
dependencies:
  gate_captcha_flutter:
    git:
      url: https://github.com/lee3010/gate-captcha-flutter.git
      ref: v0.8.0
```

Flutter 3.22 or newer. Android, iOS, web and desktop. Since 0.7.0 it is a plugin with a
little native code for app attestation (Android: Play Integrity; iOS: App Attest, iOS 14+);
other platforms stay pure Dart.

## How it fits together

1. The app shows the checkbox. When the person passes, it gets a one-time **captchaToken**.
2. The app sends the token to **its own server** with the form (login, sign-up, payout...).
3. That server checks the token once with GateCaptcha (`POST /v1/token/verify` with the
   captcha id and **secret**) before trusting the request.

The secret stays on your server. The app only holds the public captcha id.

## One-tap checkbox

```dart
GateCaptchaCheckbox(
  baseUrl: 'https://gcapi.example.com',
  captchaId: 'YOUR_CAPTCHA_ID',
  appId: 'com.yourcompany.app',       // needed when the key is locked to allowed apps
  deviceId: storedInstallId,          // a random id you store once per install (recommended)
  action: 'signup',                   // a label for this screen (optional, see below)
  onVerified: (token) => setState(() => _captchaToken = token),
)
```

Set the key to **One tap** in the console (Key settings, Verification). A key left on
**Always a puzzle** shows the puzzle every time, so the same code still works.

To clear the box (for example after your server rejected the form, since a token works
once), use a `GlobalKey<GateCaptchaCheckboxState>` and call `reset()`.

## Invisible check

For screens that already have a submit button:

```dart
final captcha = GateCaptchaOneTap(baseUrl: '...', captchaId: '...', deviceId: storedInstallId)
  ..prepare();                         // when the screen opens

Future<void> onLoginPressed() async {
  try {
    final token = await captcha.verify(context);   // a puzzle dialog only if needed
    if (token != null) await login(token);         // null: the person closed the puzzle
  } on GateCaptchaException catch (e) {
    showError(GateCaptchaStrings.of('en').messageFor(e.code));
  }
}
```

## Actions

Label each screen's check with `action:` (letters, digits, `_` and `-`, at
most 32), for example `login` or `payout`. Your server then asks GateCaptcha
to accept the token only for that screen, and only from your app:

```json
POST /v1/token/verify
{ "captchaToken": "...", "expectedAction": "payout", "expectedSource": "com.yourcompany.app" }
```

A token earned on another screen is refused (`CAP_2005`), so one solved on an
easy page can't be reused on a payout.

## Accessibility

The slider works with a keyboard (arrow keys, Shift for bigger steps, Enter)
and with TalkBack and VoiceOver (swipe up or down, double tap to submit).
People who can't do the puzzle tap **Can't do this puzzle?** and get the
accessible check instead: a few seconds of background work, no puzzle,
limited to a few times an hour per device. Its tokens say
`challengeType: "accessible"`, so your server can refuse them on screens
where it must. The key can turn it off in the GateCaptcha console.

## App attestation

Like Firebase App Check: GateCaptcha can ask the app to prove each check comes from your
real app, installed from the store, on a genuine device. Turn it on per key in the
console (Key settings, App attestation): **Monitor** counts the result toward risk,
**Enforce** gives a puzzle to every check without a valid proof.

Nothing to call in the app: `GateCaptchaClient` makes the proof when the key asks for
it and sends it with the check. Set up the platforms once:

- **Android (Play Integrity):** in Play Console, App integrity, link a Google Cloud
  project, then in Play Integrity API settings choose to manage your own response
  encryption keys and paste both keys into the console. Apps installed from outside
  Google Play also pass their Cloud project number:
  `GateCaptchaClient(..., attestor: GateCaptchaAttestor(cloudProjectNumber: 123456789))`.
- **iOS (App Attest):** add the **App Attest** capability in Xcode (entitlement
  `com.apple.developer.devicecheck.appattest-environment` = `production`), and enter
  your Apple Team ID in the console. Turn on "Accept development builds" while running
  from Xcode.
- Put the Android package name and iOS bundle id in the key's **Allowed apps**.

A device that can't make a proof (no Play Store, simulator, old iPhone) still works: in
Monitor it just doesn't get the bonus.

## Test keys

For widget tests, integration tests and local development: no account needed,
never counted or locked out. Never ship them in a release build.

| `GateCaptchaTestKeys` | Behaviour |
|---|---|
| `alwaysPass` | One tap passes at once |
| `alwaysFail` | Always the puzzle; every answer fails |
| `alwaysPuzzle` | Always the puzzle; any answer passes |
| `secretPass` / `secretFail` / `secretSpent` | For your backend's tests: every token valid / invalid / already used |

## Puzzle only

`GateCaptchaWidget(...)` draws the puzzle inline, and `showGateCaptchaPuzzle(...)` opens it
in a dialog. Both take the same `captchaId`, `baseUrl`, `transport` and language options.

Which puzzle appears is set per key in the GateCaptcha console (Key settings, Challenges): an
adaptive mix that moves to harder puzzles after repeated failures, or one puzzle only. The
SDK draws all three:

| Puzzle | What people do |
|---|---|
| Slide puzzle | Drag the piece into the gap |
| Tap in order | Tap the icons in the order shown above the picture |
| Win the line | "You are [piece]": tap the square that completes three in a row |

`onChallenge:` is called each time a new puzzle appears, if you show your own instruction
above the widget.

## Languages

English, Simplified Chinese, Traditional Chinese, Thai and Vietnamese are built in. The
widgets follow the app's current locale, so the language must be in your app's
`supportedLocales`. `zh-TW`, `zh-HK` and `zh-Hant` get Traditional Chinese.

```dart
GateCaptchaCheckbox(..., language: 'th')                                  // force one
GateCaptchaCheckbox(..., strings: GateCaptchaStrings.of('th')
    .copyWith(checkboxLabel: 'ยืนยันว่าเป็นคน'))                             // reword a text
```

API errors come with a code (`GateCaptchaException.code`, `CAP_xxxx`). Show
`strings.messageFor(code)` to people; the exception's `message` is English and meant for logs.

## When GateCaptcha is down

Choose per screen what happens if GateCaptcha can't be reached (no answer within 5 s, a
connection error or a 5xx). A refusal such as "too many attempts" is never an outage.

| `whenUnavailable` | During an outage | Use for |
|---|---|---|
| `GateCaptchaOutagePolicy.block` (default) | "Verification is unavailable" | Payouts, bank details |
| `GateCaptchaOutagePolicy.letThrough` | The box ticks; `onVerified` gets an outage token | Logins, sign-ups |

An outage token (`GateCaptchaOutage.isOutageToken(token)`) proves nothing. Your server
checks every token with GateCaptcha as usual: if GateCaptcha answers, it refuses outage
tokens (`CAP_2004`), so a bot can't skip the check by pretending GateCaptcha is down. Only
when your server can't reach GateCaptcha either does it apply the same rule as the screen.

## Your own backend in between

If devices can't reach GateCaptcha directly, implement `GateCaptchaOneTapTransport`
(`startCheck`, `check`, `fetchChallenge`, `verify`) to route the calls through your API,
and pass it as `transport:`. Keep the request bodies and the `X-Captcha-*` headers as
`GateCaptchaClient` sends them. To get the tap puzzles too, also implement
`GateCaptchaTapTransport` (`verifyTaps`, the same verify call with `{ "clicks": [...] }`)
and send `supports: gateCaptchaPuzzleTypes` when asking for a puzzle; without it, ask for
`supports: ['slide']`.

## Look

`GateCaptchaTheme` sets the colours (track, handle, success, failure, hint) and corner
radius; the checkbox uses your app's `ColorScheme` for its surface and border.

## Branding

Branding set for the key in the GateCaptcha console (Customers, the key's Branding) is
applied automatically:

- **Accent colour** for the track and spinner, unless you pass your own `theme:`.
- **Logo** in place of the GateCaptcha shield.
- **Hide the GateCaptcha label** for white-label apps.
- **Privacy and terms links** under the logo. The SDK doesn't open links itself, so they
  show only when you pass `onOpenLink`:

```dart
GateCaptchaCheckbox(
  captchaId: '...',
  baseUrl: 'https://gcapi.oppay88.com',
  onVerified: submit,
  onOpenLink: (uri) => launchUrl(uri), // url_launcher
)
```

The SDK reads it once per key (`GET /v1/branding/{captchaId}`); if that fails, the widget
uses GateCaptcha's own look. A custom transport can implement `GateCaptchaBrandingSource`.

## Example

`example/` is a small app with the slide puzzle and a sign-up form with the checkbox. Run a
GateCaptcha server, then `cd example && flutter run`.

## Licence

See [LICENSE](LICENSE): free to use in apps that verify users with a GateCaptcha service.
