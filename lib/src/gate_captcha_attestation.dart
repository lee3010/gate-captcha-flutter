import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Proof that a one-tap check comes from your real app on a real device:
/// a Play Integrity token on Android, App Attest on iOS. GateCaptcha asks for
/// it when the key's App attestation is on (console, Key settings), and
/// [GateCaptchaClient] sends it with the check. You don't call this yourself.
class GateCaptchaAttestor {
  static const MethodChannel _channel = MethodChannel('gate_captcha_flutter/attestation');

  /// Only for apps installed from outside Google Play: your Google Cloud
  /// project number. Apps from Google Play leave it out.
  final int? cloudProjectNumber;

  /// How long to wait for the device. Past it the check goes on without proof.
  final Duration timeout;

  const GateCaptchaAttestor({this.cloudProjectNumber, this.timeout = const Duration(seconds: 10)});

  /// The proof GateCaptcha asked for ([kind] is `play_integrity` or
  /// `app_attest`), bound to [requestHash]. Never throws: when the device
  /// can't make one, the proof says `unavailable` and why.
  Future<Map<String, dynamic>> proof(String kind, String requestHash) async {
    try {
      if (!kIsWeb && kind == 'play_integrity' && defaultTargetPlatform == TargetPlatform.android) {
        final token = await _channel.invokeMethod<String>('playIntegrity', {
          'nonce': requestHash,
          if (cloudProjectNumber != null) 'cloudProjectNumber': cloudProjectNumber,
        }).timeout(timeout);
        return token == null || token.isEmpty ? unavailable('no_token') : {'kind': 'play_integrity', 'token': token};
      }
      if (!kIsWeb && kind == 'app_attest' && defaultTargetPlatform == TargetPlatform.iOS) {
        final result =
            await _channel.invokeMapMethod<String, dynamic>('appAttest', {'requestHash': requestHash}).timeout(timeout);
        return result ?? unavailable('no_result');
      }
      return unavailable('wrong_platform');
    } on PlatformException catch (e) {
      return unavailable(e.message ?? e.code);
    } on MissingPluginException {
      return unavailable('no_plugin');
    } on TimeoutException {
      return unavailable('timeout');
    }
  }

  /// App Attest: GateCaptcha didn't know this device's key, so the next
  /// check makes and attests a new one.
  Future<void> reset() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;
    try {
      await _channel.invokeMethod<void>('resetAppAttest');
    } on PlatformException {
      // Nothing to do: the next check sends what it can.
    } on MissingPluginException {
      // Same.
    }
  }

  static Map<String, dynamic> unavailable(String why) =>
      {'kind': 'unavailable', 'error': why.length > 64 ? why.substring(0, 64) : why};
}
