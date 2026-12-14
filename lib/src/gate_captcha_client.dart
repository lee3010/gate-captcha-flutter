import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'gate_captcha_transport.dart';
import 'models.dart';

/// Talks to the GateCaptcha backend directly over HTTP. This is the default
/// [GateCaptchaTransport] - fine when the device can reach GateCaptcha
/// directly. This package owns its own Dio instance deliberately - it stays
/// portable across host apps regardless of how they call their own backend
/// internally.
class GateCaptchaClient implements GateCaptchaOneTapTransport {
  final String captchaId;

  /// Your Android package name or iOS bundle id. Needed when the key is
  /// locked to allowed apps in the GateCaptcha console.
  final String? appId;

  /// A stable id for this install (16-128 characters), so a device that
  /// solved a puzzle is trusted for a while and one that passes too often
  /// is noticed. Store a random id once and pass it here. When left out, a
  /// random id is used until the app restarts.
  final String? deviceId;
  final Dio _dio;

  GateCaptchaClient({
    required this.captchaId,
    required String baseUrl,
    this.appId,
    this.deviceId,
    Dio? dio,
  }) : _dio = dio ?? Dio(BaseOptions(baseUrl: baseUrl));

  static final String _sessionDeviceId = _randomId();

  static String _randomId() {
    final random = Random.secure();
    return List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  Map<String, String> get _headers => {
        'X-Captcha-Id': captchaId,
        'X-Captcha-Platform': _platform,
        'X-Captcha-Device': deviceId ?? _sessionDeviceId,
        if (appId != null && appId!.isNotEmpty) 'X-Captcha-App': appId!,
      };

  static String get _platform {
    if (kIsWeb) return 'web';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'android';
      case TargetPlatform.iOS:
        return 'ios';
      case TargetPlatform.windows:
        return 'windows';
      case TargetPlatform.macOS:
        return 'macos';
      case TargetPlatform.linux:
        return 'linux';
      case TargetPlatform.fuchsia:
        return 'app';
    }
  }

  @override
  Future<PuzzleChallenge> fetchChallenge() async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/v1/challenge',
      options: Options(headers: _headers),
      // This SDK draws the slide puzzle only, so never ask for another kind.
      data: {
        'supports': ['slide'],
      },
    );
    final data = response.data?['data'] as Map<String, dynamic>?;
    if (data == null) {
      throw GateCaptchaException('Failed to fetch a challenge.');
    }
    return PuzzleChallenge.fromJson(data);
  }

  @override
  Future<PuzzleVerifyResult> verify({
    required String challengeId,
    required double offsetX,
    required List<DragPoint> dragTrail,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/v1/challenge/$challengeId/verify',
      options: Options(headers: _headers),
      data: {
        'offsetX': offsetX,
        'dragTrail': dragTrail.map((p) => p.toJson()).toList(),
      },
    );

    final isSuccess = response.data?['isSuccess'] as bool? ?? false;
    final data = response.data?['data'] as Map<String, dynamic>?;
    return PuzzleVerifyResult(
      success: isSuccess && (data?['success'] as bool? ?? false),
      captchaToken: data?['captchaToken'] as String?,
    );
  }

  @override
  Future<OneTapSession> startCheck() async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/v1/check/start',
      options: Options(headers: _headers),
    );
    final data = response.data?['data'] as Map<String, dynamic>?;
    if (data == null) {
      throw const GateCaptchaException('Failed to start a check.');
    }
    return OneTapSession.fromJson(data);
  }

  @override
  Future<OneTapResult> check({
    required String sessionId,
    required String nonce,
    required OneTapSignals signals,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/v1/check/$sessionId',
      options: Options(headers: _headers),
      data: {
        'nonce': nonce,
        'signals': signals.toJson(),
        'supports': ['slide'],
      },
    );
    final data = response.data?['data'] as Map<String, dynamic>?;
    if (response.data?['isSuccess'] != true || data == null) {
      throw GateCaptchaException(response.data?['errorMessage'] as String? ?? 'The check failed.');
    }
    final challenge = data['challenge'] as Map<String, dynamic>?;
    return OneTapResult(
      passed: data['passed'] as bool? ?? false,
      captchaToken: data['captchaToken'] as String?,
      challenge: challenge == null ? null : PuzzleChallenge.fromJson(challenge),
    );
  }
}

class GateCaptchaException implements Exception {
  final String message;
  const GateCaptchaException(this.message);

  @override
  String toString() => 'GateCaptchaException: $message';
}
