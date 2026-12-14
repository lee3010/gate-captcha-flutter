import 'package:flutter/material.dart';

/// Visual customization, passed in by the host app so this package never
/// hardcodes colors that might clash with the app's own theme.
class GateCaptchaTheme {
  final Color trackBackground;
  final Color trackFill;
  final Color handleColor;
  final Color handleIconColor;
  final Color successColor;
  final Color failureColor;

  /// The "drag to complete the puzzle" text inside the empty track.
  final Color hintColor;
  final double borderRadius;

  const GateCaptchaTheme({
    this.trackBackground = const Color(0xFFE9ECF2),
    this.trackFill = const Color(0xFF3D6BFF),
    this.handleColor = Colors.white,
    // Explicit, not left to the ambient IconTheme - that flips between near-
    // black (light theme) and near-white (dark theme) by default, which
    // made the arrow invisible against the (always-white) handle in dark
    // mode, since both ended up the same color.
    this.handleIconColor = const Color(0xFF374151),
    this.successColor = const Color(0xFF2FB170),
    this.failureColor = const Color(0xFFE5484D),
    this.hintColor = const Color(0xFF6B7280),
    this.borderRadius = 10,
  });

  /// This theme with the customer's accent colour (from the key's branding)
  /// as the track fill and spinner colour.
  GateCaptchaTheme withAccent(Color accent) => GateCaptchaTheme(
        trackBackground: trackBackground,
        trackFill: accent,
        handleColor: handleColor,
        handleIconColor: handleIconColor,
        successColor: successColor,
        failureColor: failureColor,
        hintColor: hintColor,
        borderRadius: borderRadius,
      );
}
