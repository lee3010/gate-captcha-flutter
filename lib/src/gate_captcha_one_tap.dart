import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'gate_captcha_client.dart';
import 'gate_captcha_outage.dart';
import 'gate_captcha_strings.dart';
import 'gate_captcha_theme.dart';
import 'gate_captcha_transport.dart';
import 'gate_captcha_widget.dart';
import 'models.dart';
import 'proof_of_work.dart';

/// One tap without a checkbox ("invisible"), for screens that already have a
/// submit button: call [prepare] when the screen opens and [verify] when the
/// person taps your button. Most people pass straight away; a risky visitor
/// gets a puzzle in a dialog first.
///
/// ```dart
/// final captcha = GateCaptchaOneTap(captchaId: '...', baseUrl: '...')..prepare();
/// ...
/// final token = await captcha.verify(context);
/// if (token != null) submit(token); // your server checks it with GateCaptcha
/// ```
///
/// The key must be set to "One tap" in the GateCaptcha console; a key set to
/// "Always a puzzle" shows the puzzle every time, so this still works.
class GateCaptchaOneTap {
  final GateCaptchaOneTapTransport transport;
  final GateCaptchaTheme theme;

  /// Forces a language (`en`, `zh`, `zh-Hant`, `th`, `vi`). By default the
  /// puzzle dialog follows the app's current locale.
  final String? language;

  /// A full set of texts, e.g. `GateCaptchaStrings.of('th').copyWith(...)`.
  final GateCaptchaStrings? strings;

  /// What happens when GateCaptcha can't be reached. With
  /// [GateCaptchaOutagePolicy.letThrough], [verify] returns an outage token
  /// (see [GateCaptchaOutage]) instead of throwing.
  final GateCaptchaOutagePolicy whenUnavailable;

  /// Called whenever GateCaptcha couldn't be reached, whatever the policy,
  /// e.g. to log it.
  final ValueChanged<GateCaptchaException>? onUnavailable;

  /// Whether the app passed its own [theme]; if not, the key's accent colour
  /// (from its branding) is used.
  final bool _themeGiven;

  GateCaptchaOneTap({
    String? captchaId,
    String? baseUrl,
    String? appId,
    String? deviceId,
    String? action,
    GateCaptchaOneTapTransport? transport,
    GateCaptchaTheme? theme,
    this.language,
    this.strings,
    this.whenUnavailable = GateCaptchaOutagePolicy.block,
    this.onUnavailable,
  })  : assert(
          transport != null || (captchaId != null && baseUrl != null),
          'Provide either `transport`, or both `captchaId` and `baseUrl`.',
        ),
        transport = transport ??
            GateCaptchaClient(
              captchaId: captchaId!,
              baseUrl: baseUrl!,
              appId: appId,
              deviceId: deviceId,
              action: action,
            ),
        _themeGiven = theme != null,
        theme = theme ?? const GateCaptchaTheme();

  Future<_Prepared>? _prepared;
  Future<GateCaptchaBranding>? _brandingLoad;
  GateCaptchaBranding _branding = GateCaptchaBranding.none;

  /// The key's branding, once [loadBranding] has finished ([GateCaptchaBranding.none] until then).
  GateCaptchaBranding get branding => _branding;

  /// Reads the key's branding (once). Never throws.
  Future<GateCaptchaBranding> loadBranding() {
    final source = transport;
    return _brandingLoad ??= (source is GateCaptchaBrandingSource
            ? (source as GateCaptchaBrandingSource).fetchBranding()
            : Future.value(GateCaptchaBranding.none))
        .then((b) => _branding = b);
  }

  /// [theme], with the key's accent colour unless the app gave its own theme.
  GateCaptchaTheme get effectiveTheme {
    final accent = _branding.accentColor;
    return _themeGiven || accent == null ? theme : theme.withAccent(accent);
  }

  DateTime? _shownAt;
  int _pointerMoves = 0;

  /// Starts a check and solves its proof-of-work in the background. Call it
  /// as early as you can; [verify] calls it if you didn't.
  Future<void> prepare() {
    _shownAt ??= DateTime.now();
    loadBranding();
    final prepared = _prepared ??= _start();
    return prepared.then((_) {}, onError: (_) {});
  }

  /// Counts a mouse or finger movement over the control (used by the
  /// checkbox widget; call it from your own `Listener` if you like).
  void notePointerMove() => _pointerMoves++;

  /// Runs the check and returns a one-time captchaToken, or null when the
  /// person closed the puzzle. Throws [GateCaptchaException] when GateCaptcha
  /// can't be reached or refuses the check; show
  /// `GateCaptchaStrings.messageFor(e.code)` to the person.
  Future<String?> verify(BuildContext context, {bool? hasTouch}) async {
    _shownAt ??= DateTime.now();
    final OneTapResult result;
    try {
      final prepared = await (_prepared ??= _start());
      result = await transport.check(
        sessionId: prepared.session.sessionId,
        nonce: prepared.nonce,
        signals: OneTapSignals(
          shownToTapMs: DateTime.now().difference(_shownAt!).inMilliseconds,
          pointerMoves: _pointerMoves,
          hasTouch: hasTouch,
          language: ui.PlatformDispatcher.instance.locale.toLanguageTag(),
          timeZone: DateTime.now().timeZoneName,
        ),
      );
    } catch (e) {
      _reset();
      final error = e is GateCaptchaException ? e : GateCaptchaException('The check failed: $e');
      if (error.isOutage) {
        onUnavailable?.call(error);
        if (whenUnavailable == GateCaptchaOutagePolicy.letThrough) return GateCaptchaOutage.newToken();
      }
      throw error;
    }

    // A check works once: whatever happens next, the next verify starts fresh.
    _reset();
    if (result.passed && result.captchaToken != null) return result.captchaToken;
    final challenge = result.challenge;
    if (challenge == null || !context.mounted) return null;
    return showGateCaptchaPuzzle(
      context,
      transport: transport,
      challenge: challenge,
      theme: effectiveTheme,
      language: language,
      strings: strings,
      whenUnavailable: whenUnavailable,
      onUnavailable: onUnavailable,
    );
  }

  void _reset() {
    _prepared = null;
    _pointerMoves = 0;
  }

  Future<_Prepared> _start() async {
    final session = await transport.startCheck();
    final nonce = await solveProofOfWorkAsync(session.salt, session.bits);
    return _Prepared(session, nonce);
  }
}

class _Prepared {
  final OneTapSession session;
  final String nonce;
  const _Prepared(this.session, this.nonce);
}

/// Shows the puzzle in a centred dialog and returns the captchaToken, or null
/// when the person closes it. Texts follow the app's locale unless
/// [language], [strings], [title] or [message] say otherwise; [message] is
/// the slide puzzle's instruction (the tap puzzles show their own).
Future<String?> showGateCaptchaPuzzle(
  BuildContext context, {
  required GateCaptchaTransport transport,
  required PuzzleChallenge challenge,
  GateCaptchaTheme? theme,
  String? language,
  GateCaptchaStrings? strings,
  String? title,
  String? message,
  GateCaptchaOutagePolicy whenUnavailable = GateCaptchaOutagePolicy.block,
  ValueChanged<GateCaptchaException>? onUnavailable,
}) {
  final texts = resolveGateCaptchaStrings(context, language: language, strings: strings);
  // An adaptive key can move from the slide puzzle to a tap puzzle inside the dialog.
  final current = ValueNotifier<PuzzleChallenge>(challenge);
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 12, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(title ?? texts.puzzleTitle, style: Theme.of(dialogContext).textTheme.titleMedium),
                  ),
                  IconButton(
                    tooltip: texts.close,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(dialogContext).pop(),
                  ),
                ],
              ),
              ValueListenableBuilder<PuzzleChallenge>(
                valueListenable: current,
                builder: (_, shown, __) => shown.isTap
                    ? const SizedBox(height: 6)
                    : Padding(
                        padding: const EdgeInsets.only(right: 8, bottom: 14),
                        child: Text(shown.isRotate ? texts.rotateInstruction : message ?? texts.puzzleMessage,
                            style: Theme.of(dialogContext).textTheme.bodySmall),
                      ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GateCaptchaWidget(
                  transport: transport,
                  initialChallenge: challenge,
                  theme: theme,
                  strings: texts,
                  whenUnavailable: whenUnavailable,
                  onUnavailable: onUnavailable,
                  onChallenge: (c) => current.value = c,
                  onVerified: (token) => Navigator.of(dialogContext).pop(token),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  ).whenComplete(current.dispose);
}

enum _BoxState { idle, checking, verified, error }

/// The one-tap checkbox: "I'm human" with a box to tick, like the checkbox
/// captchas on most sign-up forms. Most people pass with that one tap; a
/// risky visitor gets a puzzle in a dialog first. [onVerified] gets
/// a one-time captchaToken for your server to check with GateCaptcha.
class GateCaptchaCheckbox extends StatefulWidget {
  final String? captchaId;
  final String? baseUrl;
  final String? appId;
  final String? deviceId;

  /// A label for this screen, e.g. `login` or `payout` (letters, digits,
  /// `_` and `-`, at most 32). It travels with the token, and your server can
  /// refuse a token earned on another screen (`expectedAction`).
  final String? action;
  final GateCaptchaOneTapTransport? transport;
  final ValueChanged<String> onVerified;

  /// Called when GateCaptcha can't be reached. The box offers a retry itself.
  final ValueChanged<Object>? onError;
  final GateCaptchaTheme theme;

  /// Forces a language (`en`, `zh`, `zh-Hant`, `th`, `vi`). By default the
  /// box follows the app's current locale.
  final String? language;

  /// A full set of texts, e.g. `GateCaptchaStrings.of('th').copyWith(...)`.
  final GateCaptchaStrings? strings;

  /// What happens when GateCaptcha can't be reached: block (the default)
  /// shows "unavailable"; letThrough ticks the box and gives [onVerified] an
  /// outage token, so people aren't locked out during an outage.
  final GateCaptchaOutagePolicy whenUnavailable;

  /// Called whenever GateCaptcha couldn't be reached, whatever the policy.
  final ValueChanged<GateCaptchaException>? onUnavailable;

  /// Override single built-in texts. Prefer [strings] for a full set.
  final String? label;
  final String? checkingText;
  final String? verifiedText;
  final String? errorText;

  /// Opens the customer's privacy and terms links (set in the key's
  /// Branding), e.g. `(uri) => launchUrl(uri)` with url_launcher. The links
  /// are shown only when this is given.
  final ValueChanged<Uri>? onOpenLink;

  final bool _themeGiven;

  GateCaptchaCheckbox({
    super.key,
    this.captchaId,
    this.baseUrl,
    this.appId,
    this.deviceId,
    this.action,
    this.transport,
    required this.onVerified,
    this.onError,
    GateCaptchaTheme? theme,
    this.language,
    this.strings,
    this.whenUnavailable = GateCaptchaOutagePolicy.block,
    this.onUnavailable,
    this.label,
    this.checkingText,
    this.verifiedText,
    this.errorText,
    this.onOpenLink,
  })  : assert(
          transport != null || (captchaId != null && baseUrl != null),
          'Provide either `transport`, or both `captchaId` and `baseUrl`.',
        ),
        _themeGiven = theme != null,
        theme = theme ?? const GateCaptchaTheme();

  @override
  State<GateCaptchaCheckbox> createState() => GateCaptchaCheckboxState();
}

/// Public so a host app can clear the box (e.g. after its own form failed and
/// the token was used): `GlobalKey<GateCaptchaCheckboxState>().currentState?.reset()`.
class GateCaptchaCheckboxState extends State<GateCaptchaCheckbox> {
  late final GateCaptchaOneTap _oneTap = GateCaptchaOneTap(
    captchaId: widget.captchaId,
    baseUrl: widget.baseUrl,
    appId: widget.appId,
    deviceId: widget.deviceId,
    action: widget.action,
    transport: widget.transport,
    theme: widget._themeGiven ? widget.theme : null,
    language: widget.language,
    strings: widget.strings,
    whenUnavailable: widget.whenUnavailable,
    onUnavailable: widget.onUnavailable,
  );

  _BoxState _state = _BoxState.idle;

  /// Why the last check failed: an API error code, or null for no connection.
  String? _errorCode;
  bool? _touch;

  @override
  void initState() {
    super.initState();
    // Solve the proof-of-work while the person reads the form.
    _oneTap.prepare();
    _oneTap.loadBranding().then((_) {
      if (mounted) setState(() {});
    });
  }

  /// Unticks the box and prepares a new check.
  void reset() {
    if (!mounted) return;
    setState(() => _state = _BoxState.idle);
    _oneTap.prepare();
  }

  Future<void> _tap() async {
    if (_state == _BoxState.checking || _state == _BoxState.verified) return;
    setState(() => _state = _BoxState.checking);
    try {
      final token = await _oneTap.verify(context, hasTouch: _touch);
      if (!mounted) return;
      if (token == null) {
        setState(() => _state = _BoxState.idle);
        _oneTap.prepare();
        return;
      }
      setState(() => _state = _BoxState.verified);
      widget.onVerified(token);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _state = _BoxState.error;
        _errorCode = e is GateCaptchaException ? e.code : null;
      });
      widget.onError?.call(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final theme = _oneTap.effectiveTheme;
    final radius = BorderRadius.circular(theme.borderRadius);
    final verified = _state == _BoxState.verified;
    final strings = resolveGateCaptchaStrings(context, language: widget.language, strings: widget.strings);

    final String message = switch (_state) {
      _BoxState.idle => widget.label ?? strings.checkboxLabel,
      _BoxState.checking => widget.checkingText ?? strings.checking,
      _BoxState.verified => widget.verifiedText ?? strings.verified,
      // No connection: "couldn't check, tap to try again"; otherwise the reason.
      _BoxState.error =>
        widget.errorText ?? (_errorCode == null ? strings.checkFailed : strings.messageFor(_errorCode)),
    };

    return Semantics(
      checked: verified,
      button: true,
      label: message,
      child: Listener(
        onPointerDown: (e) => _touch = e.kind == ui.PointerDeviceKind.touch,
        onPointerMove: (_) => _oneTap.notePointerMove(),
        child: MouseRegion(
          onHover: (_) => _oneTap.notePointerMove(),
          cursor: verified ? SystemMouseCursors.basic : SystemMouseCursors.click,
          child: Material(
            color: scheme.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: BorderSide(color: verified ? theme.successColor : scheme.outlineVariant),
            ),
            child: InkWell(
              borderRadius: radius,
              onTap: verified ? null : _tap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                child: Row(
                  children: [
                    SizedBox.square(dimension: 28, child: Center(child: _mark(scheme, theme))),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: Text(
                          message,
                          key: ValueKey(message),
                          style: text.bodyMedium?.copyWith(
                            color: _state == _BoxState.error ? theme.failureColor : scheme.onSurface,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _brandCorner(scheme, text, theme, strings),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The customer's logo (or the GateCaptcha shield), the GateCaptcha label
  /// unless the key hides it, and the customer's privacy and terms links.
  Widget _brandCorner(ColorScheme scheme, TextTheme text, GateCaptchaTheme theme, GateCaptchaStrings strings) {
    final b = _oneTap.branding;
    final small = text.labelSmall?.copyWith(color: scheme.onSurfaceVariant, fontSize: 10);
    final links = <Widget>[
      if (widget.onOpenLink != null && b.privacyUrl != null) _link(strings.privacy, b.privacyUrl!, small),
      if (widget.onOpenLink != null && b.termsUrl != null) _link(strings.terms, b.termsUrl!, small),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (b.logo != null)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 72, maxHeight: 20),
            child: Image.memory(
              b.logo!,
              height: 20,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
              errorBuilder: (_, __, ___) => Icon(Icons.shield_outlined, size: 16, color: theme.trackFill),
            ),
          )
        else
          Icon(Icons.shield_outlined, size: 16, color: theme.trackFill),
        if (!b.hideGateCaptchaLabel) ...[
          const SizedBox(height: 2),
          Text('GateCaptcha', style: small),
        ],
        if (links.isNotEmpty) ...[
          const SizedBox(height: 2),
          Row(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < links.length; i++) ...[
              if (i > 0) Text(' · ', style: small?.copyWith(fontSize: 9)),
              links[i],
            ],
          ]),
        ],
      ],
    );
  }

  Widget _link(String label, Uri uri, TextStyle? style) => Semantics(
        link: true,
        child: InkWell(
          onTap: () => widget.onOpenLink?.call(uri),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text(label, style: style?.copyWith(fontSize: 9, decoration: TextDecoration.underline)),
          ),
        ),
      );

  Widget _mark(ColorScheme scheme, GateCaptchaTheme theme) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
      child: switch (_state) {
        _BoxState.checking => SizedBox.square(
            key: const ValueKey('checking'),
            dimension: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: theme.trackFill),
          ),
        _BoxState.verified => Icon(
            Icons.check_circle,
            key: const ValueKey('verified'),
            size: 28,
            color: theme.successColor,
          ),
        _BoxState.error => Icon(
            Icons.refresh,
            key: const ValueKey('error'),
            size: 24,
            color: theme.failureColor,
          ),
        _BoxState.idle => Container(
            key: const ValueKey('idle'),
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: scheme.outline, width: 2),
            ),
          ),
      },
    );
  }
}
