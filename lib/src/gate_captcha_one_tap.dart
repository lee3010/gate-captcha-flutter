import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'gate_captcha_client.dart';
import 'gate_captcha_theme.dart';
import 'gate_captcha_transport.dart';
import 'gate_captcha_widget.dart';
import 'models.dart';
import 'proof_of_work.dart';

/// One tap without a checkbox ("invisible"), for screens that already have a
/// submit button: call [prepare] when the screen opens and [verify] when the
/// person taps your button. Most people pass straight away; a risky visitor
/// gets the slide puzzle in a dialog first.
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

  /// Title of the puzzle dialog, shown only when a puzzle is needed.
  final String puzzleTitle;

  GateCaptchaOneTap({
    String? captchaId,
    String? baseUrl,
    String? appId,
    String? deviceId,
    GateCaptchaOneTapTransport? transport,
    GateCaptchaTheme? theme,
    this.puzzleTitle = 'Quick check',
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
            ),
        theme = theme ?? const GateCaptchaTheme();

  Future<_Prepared>? _prepared;
  DateTime? _shownAt;
  int _pointerMoves = 0;

  /// Starts a check and solves its proof-of-work in the background. Call it
  /// as early as you can; [verify] calls it if you didn't.
  Future<void> prepare() {
    _shownAt ??= DateTime.now();
    final prepared = _prepared ??= _start();
    return prepared.then((_) {}, onError: (_) {});
  }

  /// Counts a mouse or finger movement over the control (used by the
  /// checkbox widget; call it from your own `Listener` if you like).
  void notePointerMove() => _pointerMoves++;

  /// Runs the check and returns a one-time captchaToken, or null when the
  /// person closed the puzzle. Throws [GateCaptchaException] when GateCaptcha
  /// can't be reached.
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
      throw e is GateCaptchaException ? e : GateCaptchaException('Could not reach GateCaptcha: $e');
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
      theme: theme,
      title: puzzleTitle,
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

/// Shows the slide puzzle in a centred dialog and returns the captchaToken,
/// or null when the person closes it.
Future<String?> showGateCaptchaPuzzle(
  BuildContext context, {
  required GateCaptchaTransport transport,
  required PuzzleChallenge challenge,
  GateCaptchaTheme? theme,
  String title = 'Quick check',
  String message = 'Slide the piece into place to continue.',
}) {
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
                    child: Text(title, style: Theme.of(dialogContext).textTheme.titleMedium),
                  ),
                  IconButton(
                    tooltip: MaterialLocalizations.of(dialogContext).closeButtonTooltip,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(dialogContext).pop(),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8, bottom: 14),
                child: Text(message, style: Theme.of(dialogContext).textTheme.bodySmall),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GateCaptchaWidget(
                  transport: transport,
                  initialChallenge: challenge,
                  theme: theme,
                  onVerified: (token) => Navigator.of(dialogContext).pop(token),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

enum _BoxState { idle, checking, verified, error }

/// The one-tap checkbox: "I'm human" with a box to tick, like the checkbox
/// captchas on most sign-up forms. Most people pass with that one tap; a
/// risky visitor gets the slide puzzle in a dialog first. [onVerified] gets
/// a one-time captchaToken for your server to check with GateCaptcha.
class GateCaptchaCheckbox extends StatefulWidget {
  final String? captchaId;
  final String? baseUrl;
  final String? appId;
  final String? deviceId;
  final GateCaptchaOneTapTransport? transport;
  final ValueChanged<String> onVerified;

  /// Called when GateCaptcha can't be reached. The box offers a retry itself.
  final ValueChanged<Object>? onError;
  final GateCaptchaTheme theme;
  final String label;
  final String checkingText;
  final String verifiedText;
  final String errorText;
  final String puzzleTitle;

  GateCaptchaCheckbox({
    super.key,
    this.captchaId,
    this.baseUrl,
    this.appId,
    this.deviceId,
    this.transport,
    required this.onVerified,
    this.onError,
    GateCaptchaTheme? theme,
    this.label = "I'm human",
    this.checkingText = 'Checking...',
    this.verifiedText = 'Verified',
    this.errorText = "Couldn't check. Tap to try again.",
    this.puzzleTitle = 'Quick check',
  })  : assert(
          transport != null || (captchaId != null && baseUrl != null),
          'Provide either `transport`, or both `captchaId` and `baseUrl`.',
        ),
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
    transport: widget.transport,
    theme: widget.theme,
    puzzleTitle: widget.puzzleTitle,
  );

  _BoxState _state = _BoxState.idle;
  bool? _touch;

  @override
  void initState() {
    super.initState();
    // Solve the proof-of-work while the person reads the form.
    _oneTap.prepare();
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
      setState(() => _state = _BoxState.error);
      widget.onError?.call(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(widget.theme.borderRadius);
    final verified = _state == _BoxState.verified;

    final String message = switch (_state) {
      _BoxState.idle => widget.label,
      _BoxState.checking => widget.checkingText,
      _BoxState.verified => widget.verifiedText,
      _BoxState.error => widget.errorText,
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
              side: BorderSide(color: verified ? widget.theme.successColor : scheme.outlineVariant),
            ),
            child: InkWell(
              borderRadius: radius,
              onTap: verified ? null : _tap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                child: Row(
                  children: [
                    SizedBox.square(dimension: 28, child: Center(child: _mark(scheme))),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: Text(
                          message,
                          key: ValueKey(message),
                          style: text.bodyMedium?.copyWith(
                            color: _state == _BoxState.error ? widget.theme.failureColor : scheme.onSurface,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Icon(Icons.shield_outlined, size: 16, color: widget.theme.trackFill),
                        const SizedBox(height: 2),
                        Text(
                          'GateCaptcha',
                          style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant, fontSize: 10),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _mark(ColorScheme scheme) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
      child: switch (_state) {
        _BoxState.checking => SizedBox.square(
            key: const ValueKey('checking'),
            dimension: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: widget.theme.trackFill),
          ),
        _BoxState.verified => Icon(
            Icons.check_circle,
            key: const ValueKey('verified'),
            size: 28,
            color: widget.theme.successColor,
          ),
        _BoxState.error => Icon(
            Icons.refresh,
            key: const ValueKey('error'),
            size: 24,
            color: widget.theme.failureColor,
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
