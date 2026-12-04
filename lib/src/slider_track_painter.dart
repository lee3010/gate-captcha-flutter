import 'package:flutter/material.dart';

import 'gate_captcha_theme.dart';

enum SliderTrackState { idle, success, failure }

/// Paints the track background and the filled portion up to the handle's
/// current position. The handle itself is a separate widget layered on top -
/// this only owns the track's two rounded-rect layers.
class SliderTrackPainter extends CustomPainter {
  final double progress;
  final SliderTrackState state;
  final GateCaptchaTheme theme;

  /// Width of the circular handle riding on this track - must match the
  /// widget's own handle size so the fill always extends to the handle's
  /// trailing edge (see [paint]).
  final double handleSize;

  SliderTrackPainter({
    required this.progress,
    required this.state,
    required this.theme,
    required this.handleSize,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Always a full stadium/pill shape (radius = half the height), so the
    // track's end caps exactly match the circular handle's silhouette - a
    // smaller radius here would leave the track's squarer corners visible
    // past the circle at the edges.
    final radius = Radius.circular(size.height / 2);
    final trackRect = Offset.zero & size;

    final backgroundPaint = Paint()..color = theme.trackBackground;
    canvas.drawRRect(RRect.fromRectAndRadius(trackRect, radius), backgroundPaint);

    // Success keeps the same brand fill color as idle - only the banner
    // above (theme.successColor) switches to green. Failure still turns the
    // track red, a clear distinct "wrong" signal.
    final fillColor = switch (state) {
      SliderTrackState.failure => theme.failureColor,
      SliderTrackState.success || SliderTrackState.idle => theme.trackFill,
    };

    // Extend all the way to the handle's trailing (right) edge - progress *
    // (trackWidth - handleSize) is the handle's own left-edge formula, plus
    // handleSize to reach its right edge - so the handle always sits fully on
    // top of the filled color with no background peeking out from behind or
    // around it. At progress 0 this still covers a handleSize-wide chunk, but
    // that's entirely hidden under the opaque handle sitting there, so it's
    // visually identical to no fill at rest.
    final fillWidth = (progress * (size.width - handleSize) + handleSize).clamp(0.0, size.width);
    if (fillWidth > 0) {
      final fillRect = Rect.fromLTWH(0, 0, fillWidth, size.height);
      canvas.drawRRect(RRect.fromRectAndRadius(fillRect, radius), Paint()..color = fillColor);
    }
  }

  @override
  bool shouldRepaint(covariant SliderTrackPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.state != state ||
      oldDelegate.theme != theme ||
      oldDelegate.handleSize != handleSize;
}
