import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'gate_captcha_client.dart';
import 'gate_captcha_outage.dart';
import 'gate_captcha_strings.dart';
import 'gate_captcha_theme.dart';
import 'gate_captcha_transport.dart';
import 'models.dart';
import 'proof_of_work.dart';
import 'slider_track_painter.dart';

/// Full-screen-or-embedded puzzle captcha: the slide puzzle, or the tap
/// puzzles (Tap in order, Win the line) when the key's puzzle mix serves one. By default it talks to
/// GateCaptcha directly over HTTP via [GateCaptchaClient] (pass [captchaId]
/// + [baseUrl]) - fine when the device can reach GateCaptcha directly. If
/// GateCaptcha itself isn't internet-reachable (e.g. it only accepts calls
/// from the host app's own backend), pass a custom [transport] instead that
/// routes these two calls however the host app already talks to its backend;
/// [captchaId]/[baseUrl] are then unused.
///
/// Either way, on a successful solve [onVerified] is called with a one-time
/// `captchaToken` - the host app sends that token to its *own* backend,
/// which re-validates it server-to-server with GateCaptcha before trusting
/// it. This widget alone is a UI, not a security boundary.
class GateCaptchaWidget extends StatefulWidget {
  final String? captchaId;
  final String? baseUrl;

  /// Android package name or iOS bundle id, sent so a key locked to allowed
  /// apps accepts this app. Unused when [transport] is given.
  final String? appId;

  /// A label for this screen, e.g. `login` or `payout` (letters, digits,
  /// `_` and `-`, at most 32). It travels with the token, and your server can
  /// refuse a token earned on another screen (`expectedAction`).
  final String? action;
  final GateCaptchaTransport? transport;
  final ValueChanged<String> onVerified;
  final VoidCallback? onFailed;
  final GateCaptchaTheme theme;
  final double trackHeight;

  /// Overrides the built-in "not quite" banner text.
  final String? failedText;

  /// Overrides the built-in "verified" banner text.
  final String? successText;

  /// Forces a language (`en`, `zh`, `zh-Hant`, `th`, `vi`). By default the
  /// widget follows the app's current locale.
  final String? language;

  /// A full set of texts, e.g. `GateCaptchaStrings.of('th').copyWith(...)`.
  final GateCaptchaStrings? strings;

  /// Skips this widget's own initial fetch-and-spin when the host app
  /// already fetched the first puzzle itself (e.g. to show a lightweight
  /// "verifying" state before the puzzle card even appears, rather than a
  /// spinner inside an already-visible card). Leave null to have the widget
  /// fetch its own first puzzle as usual.
  final PuzzleChallenge? initialChallenge;

  /// What happens when GateCaptcha can't be reached: block (the default)
  /// shows "unavailable"; letThrough calls [onVerified] with an outage token
  /// (see [GateCaptchaOutage]) so people aren't locked out during an outage.
  final GateCaptchaOutagePolicy whenUnavailable;

  /// Called whenever GateCaptcha couldn't be reached, whatever the policy.
  final ValueChanged<GateCaptchaException>? onUnavailable;

  /// Called each time a new puzzle appears, e.g. to change the instruction
  /// above the widget: an adaptive key can switch from the slide puzzle to a
  /// tap puzzle after failures.
  final ValueChanged<PuzzleChallenge>? onChallenge;

  /// Whether the app passed its own [theme]; if not, the key's accent colour
  /// (from its branding) is used.
  final bool _themeGiven;

  GateCaptchaWidget({
    super.key,
    this.captchaId,
    this.baseUrl,
    this.appId,
    this.action,
    this.transport,
    required this.onVerified,
    this.onFailed,
    GateCaptchaTheme? theme,
    this.trackHeight = 48,
    this.failedText,
    this.successText,
    this.language,
    this.strings,
    this.initialChallenge,
    this.whenUnavailable = GateCaptchaOutagePolicy.block,
    this.onUnavailable,
    this.onChallenge,
  })  : assert(
          transport != null || (captchaId != null && baseUrl != null),
          'Provide either `transport`, or both `captchaId` and `baseUrl`.',
        ),
        _themeGiven = theme != null,
        theme = theme ?? const GateCaptchaTheme();

  @override
  State<GateCaptchaWidget> createState() => GateCaptchaWidgetState();
}

/// Public so a host app can reload the puzzle from outside - e.g. a refresh
/// button placed next to its own title text, rather than the fixed in-image
/// overlay this widget used to draw itself. Attach a
/// `GlobalKey<GateCaptchaWidgetState>` to the widget's `key:` and call
/// `.reload()` on it.
class GateCaptchaWidgetState extends State<GateCaptchaWidget> {
  GateCaptchaBranding _branding = GateCaptchaBranding.none;

  /// The app's theme, or the default one in the key's accent colour.
  GateCaptchaTheme get _theme {
    final accent = _branding.accentColor;
    return widget._themeGiven || accent == null ? widget.theme : widget.theme.withAccent(accent);
  }

  late final GateCaptchaTransport _transport = widget.transport ??
      GateCaptchaClient(
        captchaId: widget.captchaId!,
        baseUrl: widget.baseUrl!,
        appId: widget.appId,
        action: widget.action,
      );

  PuzzleChallenge? _challenge;

  /// Set when loading failed: the API error code, or '' for no connection.
  String? _loadError;
  bool _loading = true;
  bool _verifying = false;

  /// The accessible check ("Can't do this puzzle?") is running.
  bool _accessible = false;

  /// The key asks everyone to do the puzzle, so the link is hidden.
  bool _altRefused = false;

  bool get _canUseAccessible => _transport is GateCaptchaAccessibleTransport && !_altRefused;

  double _progress = 0;
  SliderTrackState _trackState = SliderTrackState.idle;
  DateTime? _dragStartTime;
  final List<DragPoint> _dragTrail = [];
  double _dragStartY = 0;

  /// Tap puzzles: the taps so far and when the puzzle appeared.
  final List<TapPoint> _taps = [];
  DateTime _shownAt = DateTime.now();

  /// A tap puzzle arrived but the transport can't send a tap answer.
  static const _unsupportedCode = 'unsupported_puzzle';

  @override
  void initState() {
    super.initState();
    final source = _transport;
    if (!widget._themeGiven && source is GateCaptchaBrandingSource) {
      (source as GateCaptchaBrandingSource).fetchBranding().then((b) {
        if (mounted && b.accentColor != null) setState(() => _branding = b);
      });
    }
    if (widget.initialChallenge != null) {
      _challenge = widget.initialChallenge;
      _loading = false;
      if (!_canShow(_challenge!)) _loadError = _unsupportedCode;
    } else {
      _loadChallenge();
    }
  }

  /// Fetches a fresh puzzle, discarding any in-progress drag. Safe to call
  /// while idle; ignored while a verify attempt is in flight.
  Future<void> reload() async {
    if (_verifying) return;
    await _loadChallenge();
  }

  /// Reports an outage and, on a screen that lets people through, finishes
  /// with an outage token. Returns true when it did.
  bool _letThroughOnOutage(Object error) {
    if (error is! GateCaptchaException || !error.isOutage) return false;
    widget.onUnavailable?.call(error);
    if (widget.whenUnavailable != GateCaptchaOutagePolicy.letThrough) return false;
    widget.onVerified(GateCaptchaOutage.newToken());
    return true;
  }

  Future<void> _loadChallenge() async {
    setState(() {
      _loading = true;
      _loadError = null;
      _progress = 0;
      _trackState = SliderTrackState.idle;
      _dragTrail.clear();
      _taps.clear();
    });

    try {
      final challenge = await _transport.fetchChallenge();
      if (!mounted) return;
      setState(() {
        _challenge = challenge;
        _loading = false;
        _shownAt = DateTime.now();
        if (!_canShow(challenge)) _loadError = _unsupportedCode;
      });
      widget.onChallenge?.call(challenge);
    } catch (e) {
      if (!mounted) return;
      if (_letThroughOnOutage(e)) return;
      setState(() {
        _loadError = e is GateCaptchaException ? (e.code ?? '') : '';
        _loading = false;
      });
    }
  }

  bool _canShow(PuzzleChallenge c) => !c.isTap || _transport is GateCaptchaTapTransport;

  /// A tap on the picture of a tap puzzle, in display pixels at [scale].
  void _onTap(TapUpDetails details, double scale) {
    final challenge = _challenge;
    if (_verifying || challenge == null || _trackState != SliderTrackState.idle) return;
    if (_taps.length >= challenge.clickCount) return;
    final p = details.localPosition;
    setState(() => _taps.add(TapPoint(
          (p.dx / scale).clamp(0, challenge.canvasWidth).toDouble(),
          (p.dy / scale).clamp(0, challenge.canvasHeight).toDouble(),
          DateTime.now().difference(_shownAt).inMilliseconds.toDouble(),
        )));
    if (_taps.length == challenge.clickCount) {
      // A short pause so the last marker is seen before the answer goes.
      Future.delayed(const Duration(milliseconds: 250), () {
        if (mounted && identical(_challenge, challenge))
          _send(
              challenge,
              () => (_transport as GateCaptchaTapTransport)
                  .verifyTaps(challengeId: challenge.challengeId, taps: List.of(_taps)));
      });
    }
  }

  /// The slider's answer at the far end: the piece's travel, or for Rotate a full turn (degrees).
  double _canvasOffsetRange(PuzzleChallenge c) => c.isRotate ? 360 : (c.canvasWidth - c.pieceWidth).toDouble();

  void _onDragStart(DragStartDetails details) {
    if (_verifying || _trackState != SliderTrackState.idle) return;
    _dragStartTime = DateTime.now();
    _dragStartY = details.globalPosition.dy;
    _dragTrail
      ..clear()
      ..add(const DragPoint(0, 0, 0));
  }

  void _onDragUpdate(DragUpdateDetails details, double trackWidth) {
    if (_verifying || _challenge == null || _dragStartTime == null) return;
    final delta = details.primaryDelta ?? 0;
    final next = (_progress + (delta / trackWidth)).clamp(0.0, 1.0);
    final canvasX = next * _canvasOffsetRange(_challenge!);
    final elapsedMs = DateTime.now().difference(_dragStartTime!).inMilliseconds.toDouble();
    setState(() => _progress = next);
    _dragTrail.add(DragPoint(canvasX, elapsedMs, details.globalPosition.dy - _dragStartY));
  }

  Future<void> _onDragEnd(DragEndDetails details) => _submit();

  /// Keyboard (arrow keys) and screen readers (swipe up/down on the slider)
  /// move the piece in steps; Enter or a double tap submits.
  void _nudge(double delta) {
    if (_verifying || _challenge == null || _trackState != SliderTrackState.idle) return;
    if (_dragStartTime == null || _dragTrail.isEmpty) {
      _dragStartTime = DateTime.now();
      _dragTrail
        ..clear()
        ..add(const DragPoint(0, 0));
    }
    final next = (_progress + delta).clamp(0.0, 1.0);
    setState(() => _progress = next);
    _dragTrail.add(DragPoint(
      next * _canvasOffsetRange(_challenge!),
      DateTime.now().difference(_dragStartTime!).inMilliseconds.toDouble(),
    ));
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final step = HardwareKeyboard.instance.isShiftPressed ? 0.1 : 0.02;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowRight) {
      _nudge(step);
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      _nudge(-step);
    } else if ((key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space) && _dragTrail.length > 1) {
      _submit();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  /// "Can't do this puzzle?": swaps the puzzle for the accessible check, a
  /// few seconds of background work and no puzzle.
  Future<void> _useAccessible() async {
    final transport = _transport;
    final challenge = _challenge;
    if (_verifying || _accessible || challenge == null || transport is! GateCaptchaAccessibleTransport) return;
    setState(() => _accessible = true);
    try {
      final session = await transport.startAccessible(challenge.challengeId);
      final nonce = await solveProofOfWorkAsync(session.salt, session.bits);
      final result = await transport.check(sessionId: session.sessionId, nonce: nonce, signals: const OneTapSignals());
      if (!mounted) return;
      if (result.passed && result.captchaToken != null) {
        widget.onVerified(result.captchaToken!);
        return;
      }

      setState(() => _accessible = false);
      await _loadChallenge();
    } catch (e) {
      if (!mounted) return;
      if (_letThroughOnOutage(e)) return;
      setState(() {
        _accessible = false;
        if (e is GateCaptchaException && e.code == 'CAP_2007') _altRefused = true;
        _challenge = null;
        _loadError = e is GateCaptchaException ? (e.code ?? '') : '';
      });
    }
  }

  Future<void> _submit() async {
    if (_verifying || _challenge == null || _dragStartTime == null) return;
    final challenge = _challenge!;
    final offsetX = _progress * _canvasOffsetRange(challenge);
    await _send(
      challenge,
      () => _transport.verify(
        challengeId: challenge.challengeId,
        offsetX: offsetX,
        dragTrail: List.of(_dragTrail),
      ),
    );
  }

  /// Sends an answer and shows the result: a token, or a fresh puzzle.
  Future<void> _send(PuzzleChallenge challenge, Future<PuzzleVerifyResult> Function() call) async {
    if (_verifying) return;
    setState(() => _verifying = true);
    PuzzleVerifyResult? result;
    try {
      result = await call();
    } catch (e) {
      result = null;
      if (mounted && _letThroughOnOutage(e)) {
        setState(() => _verifying = false);
        return;
      }
    }

    if (!mounted) return;
    // Reset immediately so the handle isn't still showing a "busy" state
    // while the failure flash plays and the next puzzle loads in the
    // background - those have their own state (trackState/image swap).
    setState(() => _verifying = false);

    if (result != null && result.success && result.captchaToken != null) {
      setState(() => _trackState = SliderTrackState.success);
      await Future.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      widget.onVerified(result.captchaToken!);
    } else {
      await _handleFailure();
    }
  }

  Future<void> _handleFailure() async {
    setState(() => _trackState = SliderTrackState.failure);
    widget.onFailed?.call();
    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    // The challenge was burned by the verify attempt regardless of outcome -
    // always fetch a fresh one rather than letting the user retry the same puzzle.
    await _loadChallenge();
  }

  @override
  Widget build(BuildContext context) {
    final strings = resolveGateCaptchaStrings(context, language: widget.language, strings: widget.strings);
    if (_accessible) {
      return AspectRatio(
        aspectRatio: 2,
        child: Semantics(
          liveRegion: true,
          label: strings.altChecking,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 12),
                  ExcludeSemantics(child: Text(strings.altChecking, textAlign: TextAlign.center)),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (_loading && _challenge == null) {
      return AspectRatio(
        aspectRatio: 2,
        child: Center(
          child: Semantics(label: strings.loading, child: const CircularProgressIndicator()),
        ),
      );
    }

    if (_loadError != null) {
      return AspectRatio(
        aspectRatio: 2,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _loadError!.isEmpty ? strings.loadError : strings.messageFor(_loadError),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _loadChallenge,
                icon: const Icon(Icons.refresh),
                label: Text(strings.retry),
              ),
            ],
          ),
        ),
      );
    }

    final challenge = _challenge!;
    if (challenge.isTap) return _buildTap(challenge, strings);
    return LayoutBuilder(
      builder: (context, constraints) {
        final displayWidth = constraints.maxWidth;
        final scale = displayWidth / challenge.canvasWidth;
        // Rotate's round picture sits in the same 2:1 frame as the slide puzzle.
        final displayHeight = challenge.isRotate ? displayWidth / 2 : challenge.canvasHeight * scale;
        final displayPieceWidth = challenge.pieceWidth * scale;
        final displayPieceHeight = challenge.pieceHeight * scale;
        final pieceLeft = _progress * (displayWidth - displayPieceWidth);
        final pieceTop = challenge.pieceY * scale;

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(_theme.borderRadius),
              child: SizedBox(
                width: displayWidth,
                height: displayHeight,
                child: Stack(
                  children: [
                    if (challenge.isRotate)
                      Positioned.fill(
                        child: ColoredBox(
                          color: _theme.trackBackground,
                          child: Center(
                            child: Transform.rotate(
                              angle: _progress * 2 * math.pi,
                              child: Image.memory(
                                challenge.backgroundImage,
                                width: displayHeight - 16,
                                height: displayHeight - 16,
                                gaplessPlayback: true,
                                semanticLabel: strings.rotateInstruction,
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      Image.memory(
                        challenge.backgroundImage,
                        width: displayWidth,
                        height: displayHeight,
                        fit: BoxFit.fill,
                        gaplessPlayback: true,
                      ),
                    if (!challenge.isRotate)
                      Positioned(
                        left: pieceLeft,
                        top: pieceTop,
                        child: Image.memory(
                          challenge.pieceImage,
                          width: displayPieceWidth,
                          height: displayPieceHeight,
                          gaplessPlayback: true,
                        ),
                      ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: _FeedbackBanner(
                        state: _trackState,
                        theme: _theme,
                        successText: widget.successText ?? strings.puzzleSolved,
                        failedText: widget.failedText ?? strings.puzzleFailed,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: widget.trackHeight,
              width: displayWidth,
              child: GestureDetector(
                onHorizontalDragStart: _onDragStart,
                onHorizontalDragUpdate: (d) => _onDragUpdate(d, displayWidth - widget.trackHeight),
                onHorizontalDragEnd: _onDragEnd,
                child: Stack(
                  children: [
                    CustomPaint(
                      size: Size(displayWidth, widget.trackHeight),
                      painter: SliderTrackPainter(
                        progress: _progress,
                        state: _trackState,
                        theme: _theme,
                        handleSize: widget.trackHeight,
                      ),
                    ),
                    // The hint fades out as soon as the drag starts.
                    Positioned.fill(
                      child: IgnorePointer(
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 150),
                          opacity: _progress == 0 && _trackState == SliderTrackState.idle ? 1 : 0,
                          child: Padding(
                            padding: EdgeInsets.only(left: widget.trackHeight + 8, right: 12),
                            child: Center(
                              child: Text(
                                strings.slideHint,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 13, color: _theme.hintColor),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: _progress * (displayWidth - widget.trackHeight),
                      child: Focus(
                        onKeyEvent: _onKey,
                        child: Builder(
                          builder: (context) => Semantics(
                            slider: true,
                            focused: Focus.of(context).hasFocus,
                            label: strings.sliderLabel,
                            value: '${(_progress * 100).round()}%',
                            increasedValue: '${((_progress + 0.02).clamp(0.0, 1.0) * 100).round()}%',
                            decreasedValue: '${((_progress - 0.02).clamp(0.0, 1.0) * 100).round()}%',
                            onIncrease: () => _nudge(0.02),
                            onDecrease: () => _nudge(-0.02),
                            onTap: _dragTrail.length > 1 ? _submit : null,
                            child: DecoratedBox(
                              // A visible focus ring for keyboard users.
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: Focus.of(context).hasFocus
                                    ? [BoxShadow(color: _theme.handleColor.withAlpha(110), spreadRadius: 3)]
                                    : null,
                              ),
                              child: _SliderHandle(
                                size: widget.trackHeight,
                                color: _theme.handleColor,
                                iconColor: _theme.handleIconColor,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_canUseAccessible) _altLink(displayWidth, strings),
          ],
        );
      },
    );
  }

  Widget _altLink(double width, GateCaptchaStrings strings) => SizedBox(
        width: width,
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: _verifying ? null : _useAccessible,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              minimumSize: const Size(48, 40),
              textStyle: const TextStyle(fontSize: 13, decoration: TextDecoration.underline),
            ),
            child: Text(strings.altLink),
          ),
        ),
      );

  /// Tap in order and Win the line: the instruction with its prompt image,
  /// then the picture to tap, with a marker on each tap.
  Widget _buildTap(PuzzleChallenge challenge, GateCaptchaStrings strings) {
    final line = challenge.type == 'line';
    final textStyle = TextStyle(fontSize: 13, color: _theme.hintColor);
    return LayoutBuilder(
      builder: (context, constraints) {
        final displayWidth = constraints.maxWidth;
        final scale = displayWidth / challenge.canvasWidth;
        final displayHeight = challenge.canvasHeight * scale;
        // The prompt keeps a readable size whatever the widget's width.
        final promptHeight = challenge.promptHeight == 0 ? 28.0 : (challenge.promptHeight * scale).clamp(24.0, 36.0);
        final promptWidth =
            challenge.promptHeight == 0 ? null : challenge.promptWidth * promptHeight / challenge.promptHeight;
        const marker = 26.0;

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              container: true,
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 4,
                children: [
                  Text(line ? strings.lineYouAre : strings.clickInstruction, style: textStyle),
                  if (challenge.promptImage != null)
                    ExcludeSemantics(
                      child: Image.memory(challenge.promptImage!,
                          height: promptHeight, width: promptWidth, gaplessPlayback: true),
                    ),
                  if (line) Text(strings.lineInstruction, style: textStyle),
                ],
              ),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(_theme.borderRadius),
              child: Semantics(
                image: true,
                label: strings.tapPictureLabel,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) => _onTap(d, scale),
                  child: SizedBox(
                    width: displayWidth,
                    height: displayHeight,
                    child: Stack(
                      children: [
                        Image.memory(
                          challenge.backgroundImage,
                          width: displayWidth,
                          height: displayHeight,
                          fit: BoxFit.fill,
                          gaplessPlayback: true,
                        ),
                        for (var i = 0; i < _taps.length; i++)
                          Positioned(
                            left: _taps[i].x * scale - marker / 2,
                            top: _taps[i].y * scale - marker / 2,
                            child: IgnorePointer(
                              child:
                                  _TapMarker(size: marker, color: _theme.handleColor, label: line ? null : '${i + 1}'),
                            ),
                          ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: _FeedbackBanner(
                            state: _trackState,
                            theme: _theme,
                            successText: widget.successText ?? strings.puzzleSolved,
                            failedText: widget.failedText ?? strings.puzzleFailed,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (_canUseAccessible) ...[const SizedBox(height: 4), _altLink(displayWidth, strings)],
          ],
        );
      },
    );
  }
}

/// Where the person tapped: a filled dot with a white ring, numbered for Tap
/// in order.
class _TapMarker extends StatelessWidget {
  final double size;
  final Color color;
  final String? label;

  const _TapMarker({required this.size, required this.color, this.label});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4, offset: Offset(0, 1))],
        ),
        child: label == null
            ? null
            : Text(label!, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
      );
}

class _SliderHandle extends StatelessWidget {
  final double size;
  final Color color;
  final Color iconColor;

  const _SliderHandle({
    required this.size,
    required this.color,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2))],
      ),
      alignment: Alignment.center,
      child: Icon(Icons.arrow_forward, size: size * 0.5, color: iconColor),
    );
  }
}

/// A GeeTest-style status bar that slides up over the bottom edge of the
/// puzzle image on success/failure, instead of the slider handle itself
/// changing icon. Hidden (slid fully below the image, clipped by the
/// surrounding ClipRRect) while idle.
class _FeedbackBanner extends StatelessWidget {
  final SliderTrackState state;
  final GateCaptchaTheme theme;
  final String successText;
  final String failedText;

  const _FeedbackBanner({
    required this.state,
    required this.theme,
    required this.successText,
    required this.failedText,
  });

  @override
  Widget build(BuildContext context) {
    final visible = state != SliderTrackState.idle;
    final isSuccess = state == SliderTrackState.success;

    return AnimatedSlide(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      offset: visible ? Offset.zero : const Offset(0, 1),
      child: Container(
        height: 32,
        color: isSuccess ? theme.successColor : theme.failureColor,
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(isSuccess ? Icons.check_circle : Icons.cancel, size: 16, color: Colors.white),
            const SizedBox(width: 6),
            Text(
              isSuccess ? successText : failedText,
              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }
}
