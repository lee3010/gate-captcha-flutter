import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'gate_captcha_attestation.dart';
import 'gate_captcha_transport.dart';
import 'models.dart';

/// Talks to the GateCaptcha backend directly over HTTP. This is the default
/// [GateCaptchaTransport] - fine when the device can reach GateCaptcha
/// directly. This package owns its own Dio instance deliberately - it stays
/// portable across host apps regardless of how they call their own backend
/// internally.
/// Whether [action] is a valid label: 1-32 letters, digits, `_` or `-`.
bool isValidGateCaptchaAction(String action) => RegExp(r'^[A-Za-z0-9_-]{1,32}$').hasMatch(action);

class GateCaptchaClient implements GateCaptchaAccessibleTransport, GateCaptchaTapTransport, GateCaptchaBrandingSource {
  final String captchaId;

  /// Your Android package name or iOS bundle id. Needed when the key is
  /// locked to allowed apps in the GateCaptcha console.
  final String? appId;

  /// A stable id for this install (16-128 characters), so a device that
  /// solved a puzzle is trusted for a while and one that passes too often
  /// is noticed. Store a random id once and pass it here. When left out, a
  /// random id is used until the app restarts.
  final String? deviceId;

  /// A label for this screen, e.g. `login` or `payout` (letters, digits,
  /// `_` and `-`, at most 32). It travels with the token, and your server can
  /// refuse a token earned on another screen (`expectedAction`).
  final String? action;

  /// Makes the app attestation (Play Integrity, App Attest) when the key asks
  /// for it. Pass one with `cloudProjectNumber` for an Android app installed
  /// from outside Google Play.
  final GateCaptchaAttestor attestor;
  final Dio _dio;

  /// Proofs being made for started checks, by session id: started as soon as
  /// the session arrives, so they're ready by the time of the tap.
  final Map<String, Future<Map<String, dynamic>>> _proofs = {};

  GateCaptchaClient({
    required this.captchaId,
    required String baseUrl,
    this.appId,
    this.deviceId,
    this.action,
    this.attestor = const GateCaptchaAttestor(),
    Dio? dio,
  })  : assert(action == null || isValidGateCaptchaAction(action), 'action: 1-32 letters, digits, "_" or "-"'),
        _dio = dio ??
            Dio(BaseOptions(
              baseUrl: baseUrl,
              // Give up quickly when GateCaptcha is down, so a screen that lets
              // people through ("fail open") doesn't keep them waiting.
              connectTimeout: const Duration(seconds: 5),
              sendTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 10),
            ));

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
        if (action != null && action!.isNotEmpty) 'X-Captcha-Action': action!,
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

  /// Posts to the API and turns HTTP and API failures into a
  /// [GateCaptchaException] with the API's error code.
  Future<Map<String, dynamic>?> _post(String path, [Object? data]) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(path, options: Options(headers: _headers), data: data);
      return response.data;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      // No answer at all, or a server error: GateCaptcha itself is down. A
      // 4xx is GateCaptcha working and saying no, which is never an outage.
      if (e.response == null || (status != null && status >= 500)) {
        throw GateCaptchaException(e.message ?? 'Could not reach GateCaptcha.', isOutage: true);
      }
      final body = e.response?.data;
      if (body is Map && body['errorCode'] is String) {
        throw GateCaptchaException(body['errorMessage'] as String? ?? 'Request failed.',
            code: body['errorCode'] as String);
      }
      if (e.response?.statusCode == 429) {
        throw const GateCaptchaException('Too many requests.', code: 'CAP_1007');
      }
      throw GateCaptchaException(e.message ?? 'Request failed.', code: 'HTTP_$status');
    }
  }

  static Map<String, dynamic> _data(Map<String, dynamic>? body) {
    final data = body?['data'];
    if (body?['isSuccess'] == true && data is Map<String, dynamic>) return data;
    throw GateCaptchaException(
      body?['errorMessage'] as String? ?? 'GateCaptcha returned no data.',
      code: body?['errorCode'] as String? ?? 'CAP_1006',
    );
  }

  @override
  Future<PuzzleChallenge> fetchChallenge() async {
    final body = await _post('/v1/challenge', {
      'supports': gateCaptchaPuzzleTypes,
    });
    return PuzzleChallenge.fromJson(_data(body));
  }

  @override
  Future<PuzzleVerifyResult> verify({
    required String challengeId,
    required double offsetX,
    required List<DragPoint> dragTrail,
  }) async {
    final body = await _post('/v1/challenge/$challengeId/verify', {
      'offsetX': offsetX,
      'dragTrail': dragTrail.map((p) => p.toJson()).toList(),
    });
    // A wrong answer is a normal result, not an error.
    final data = body?['data'] as Map<String, dynamic>?;
    return PuzzleVerifyResult(
      success: body?['isSuccess'] == true && (data?['success'] as bool? ?? false),
      captchaToken: data?['captchaToken'] as String?,
    );
  }

  @override
  Future<PuzzleVerifyResult> verifyTaps({required String challengeId, required List<TapPoint> taps}) async {
    final body = await _post('/v1/challenge/$challengeId/verify', {
      'clicks': taps.map((p) => p.toJson()).toList(),
    });
    final data = body?['data'] as Map<String, dynamic>?;
    return PuzzleVerifyResult(
      success: body?['isSuccess'] == true && (data?['success'] as bool? ?? false),
      captchaToken: data?['captchaToken'] as String?,
    );
  }

  /// One branding request per key and API for the life of the app.
  static final Map<String, Future<GateCaptchaBranding>> _brandingCache = {};

  @override
  Future<GateCaptchaBranding> fetchBranding() =>
      _brandingCache['${_dio.options.baseUrl}|$captchaId'] ??= _loadBranding();

  Future<GateCaptchaBranding> _loadBranding() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/v1/branding/${Uri.encodeComponent(captchaId)}');
      final body = response.data;
      final data = body?['data'];
      return body?['isSuccess'] == true && data is Map<String, dynamic>
          ? GateCaptchaBranding.fromJson(data)
          : GateCaptchaBranding.none;
    } catch (_) {
      // Branding is decoration: never let it stop the widget. Try again next start.
      _brandingCache.remove('${_dio.options.baseUrl}|$captchaId');
      return GateCaptchaBranding.none;
    }
  }

  @override
  Future<OneTapSession> startAccessible(String challengeId) async =>
      OneTapSession.fromJson(_data(await _post('/v1/challenge/$challengeId/alternative')));

  @override
  Future<OneTapSession> startCheck() async {
    final session = OneTapSession.fromJson(_data(await _post('/v1/check/start')));
    final kind = session.attest;
    final hash = session.attestRequestHash;
    if (kind != null && hash != null) {
      // Checks started and never sent shouldn't pile up.
      if (_proofs.length >= 8) _proofs.remove(_proofs.keys.first);
      _proofs[session.sessionId] = attestor.proof(kind, hash);
    }
    return session;
  }

  @override
  Future<OneTapResult> check({
    required String sessionId,
    required String nonce,
    required OneTapSignals signals,
  }) async {
    final proof = await _proofs.remove(sessionId);
    final data = _data(await _post('/v1/check/$sessionId', {
      'nonce': nonce,
      'signals': signals.toJson(),
      'supports': gateCaptchaPuzzleTypes,
      if (proof != null) 'attestation': proof,
    }));
    if (data['attestReset'] == true) {
      // GateCaptcha didn't know this device's App Attest key: make a new one next time.
      await attestor.reset();
    }
    final challenge = data['challenge'] as Map<String, dynamic>?;
    return OneTapResult(
      passed: data['passed'] as bool? ?? false,
      captchaToken: data['captchaToken'] as String?,
      challenge: challenge == null ? null : PuzzleChallenge.fromJson(challenge),
    );
  }
}

/// A call to GateCaptcha failed. [code] is the API's error code
/// (`CAP_xxxx`), or null when GateCaptcha couldn't be reached. Show
/// `GateCaptchaStrings.messageFor(code)` to people, not [message], which is
/// English and meant for logs.
class GateCaptchaException implements Exception {
  final String message;
  final String? code;

  /// True when GateCaptcha couldn't be reached or failed on its side (no
  /// answer, timeout, or a 5xx), as opposed to GateCaptcha answering "no".
  final bool isOutage;
  const GateCaptchaException(this.message, {this.code, this.isOutage = false});

  @override
  String toString() => code == null ? 'GateCaptchaException: $message' : 'GateCaptchaException($code): $message';
}
