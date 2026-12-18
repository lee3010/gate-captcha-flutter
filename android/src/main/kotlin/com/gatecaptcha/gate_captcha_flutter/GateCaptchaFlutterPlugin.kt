package com.gatecaptcha.gate_captcha_flutter

import android.content.Context
import com.google.android.play.core.integrity.IntegrityManagerFactory
import com.google.android.play.core.integrity.IntegrityServiceException
import com.google.android.play.core.integrity.IntegrityTokenRequest
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * App attestation for GateCaptcha's one-tap check on Android: a Play Integrity token for the check.
 *
 * It is a classic request, because only classic tokens can be decrypted by the customer's own
 * server (GateCaptcha) with the response-encryption keys from Play Console. The nonce is the
 * check's request hash, so the token can't be used for another check.
 */
class GateCaptchaFlutterPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var context: Context

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "gate_captcha_flutter/attestation")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "playIntegrity" -> playIntegrity(call, result)
            else -> result.notImplemented()
        }
    }

    private fun playIntegrity(call: MethodCall, result: MethodChannel.Result) {
        val nonce = call.argument<String>("nonce")
        if (nonce.isNullOrEmpty()) {
            result.error("bad_args", "nonce is required", null)
            return
        }

        val request = IntegrityTokenRequest.builder().setNonce(nonce)
        // Only apps installed from outside Google Play need it; Play apps are linked in Play Console.
        call.argument<Number>("cloudProjectNumber")?.let { request.setCloudProjectNumber(it.toLong()) }

        try {
            IntegrityManagerFactory.create(context)
                .requestIntegrityToken(request.build())
                .addOnSuccessListener { response -> result.success(response.token()) }
                .addOnFailureListener { e ->
                    // For example no Play Store, Play services too old, or no network: the server treats it as "no proof".
                    val code = (e as? IntegrityServiceException)?.errorCode
                    result.error("unavailable", if (code != null) "play_integrity_$code" else "play_integrity_error", null)
                }
        } catch (e: Exception) {
            result.error("unavailable", "play_integrity_error", null)
        }
    }
}
