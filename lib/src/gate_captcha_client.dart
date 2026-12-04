import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'gate_captcha_transport.dart';
import 'models.dart';

/// Talks to the GateCaptcha backend directly over HTTP. This is the default
/// [GateCaptchaTransport] - fine when the device can reach GateCaptcha
/// directly. This package owns its own Dio instance deliberately - it stays
/// portable across host apps regardless of how they call their own backend
/// internally.
class GateCaptchaClient implements GateCaptchaTransport {
  final String captchaId;

  /// Your Android package name or iOS bundle id. Needed when the key is
  /// locked to allowed apps in the GateCaptcha console.
  final String? appId;
  final Dio _dio;

  GateCaptchaClient({
    required this.captchaId,
    required String baseUrl,
    this.appId,
    Dio? dio,
  }) : _dio = dio ?? Dio(BaseOptions(baseUrl: baseUrl));

  Map<String, String> get _headers => {
        'X-Captcha-Id': captchaId,
        'X-Captcha-Platform': _platform,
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
}

class GateCaptchaException implements Exception {
  final String message;
  const GateCaptchaException(this.message);

  @override
  String toString() => 'GateCaptchaException: $message';
}
