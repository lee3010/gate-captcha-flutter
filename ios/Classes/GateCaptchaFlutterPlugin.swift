import CryptoKit
import DeviceCheck
import Flutter
import UIKit

/// App attestation for GateCaptcha's one-tap check on iOS, with Apple App Attest.
///
/// The first check on a device makes a key in the Secure Enclave and attests it (Apple signs that it
/// belongs to this app); later checks only sign an assertion with that key. The client data is the
/// check's request hash, so a proof can't be used for another check.
public class GateCaptchaFlutterPlugin: NSObject, FlutterPlugin {
  private static let keyIdDefault = "com.gatecaptcha.appattest.keyId"

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "gate_captcha_flutter/attestation", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(GateCaptchaFlutterPlugin(), channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "appAttest":
      guard let args = call.arguments as? [String: Any], let requestHash = args["requestHash"] as? String else {
        result(FlutterError(code: "bad_args", message: "requestHash is required", details: nil))
        return
      }
      appAttest(requestHash: requestHash, result: result)
    case "resetAppAttest":
      UserDefaults.standard.removeObject(forKey: Self.keyIdDefault)
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func appAttest(requestHash: String, result: @escaping FlutterResult) {
    guard #available(iOS 14.0, *) else {
      result(Self.unavailable("ios_too_old"))
      return
    }
    let service = DCAppAttestService.shared
    // False on the simulator and on some older devices.
    guard service.isSupported else {
      result(Self.unavailable("not_supported"))
      return
    }

    let clientDataHash = Data(SHA256.hash(data: Data(requestHash.utf8)))
    if let keyId = UserDefaults.standard.string(forKey: Self.keyIdDefault) {
      service.generateAssertion(keyId, clientDataHash: clientDataHash) { assertion, _ in
        DispatchQueue.main.async {
          if let assertion = assertion {
            result(["kind": "app_attest_assertion", "token": assertion.base64EncodedString(), "keyId": keyId])
          } else {
            // The key is gone (for example the app was restored onto a new phone): make a new one.
            UserDefaults.standard.removeObject(forKey: Self.keyIdDefault)
            self.attestNewKey(service: service, clientDataHash: clientDataHash, result: result)
          }
        }
      }
    } else {
      attestNewKey(service: service, clientDataHash: clientDataHash, result: result)
    }
  }

  @available(iOS 14.0, *)
  private func attestNewKey(service: DCAppAttestService, clientDataHash: Data, result: @escaping FlutterResult) {
    service.generateKey { keyId, error in
      guard let keyId = keyId else {
        DispatchQueue.main.async { result(Self.unavailable(Self.code(error, "generate_key"))) }
        return
      }
      service.attestKey(keyId, clientDataHash: clientDataHash) { attestation, error in
        DispatchQueue.main.async {
          guard let attestation = attestation else {
            result(Self.unavailable(Self.code(error, "attest_key")))
            return
          }
          // Kept only once Apple has attested it; the server says (attestReset) if it doesn't know it.
          UserDefaults.standard.set(keyId, forKey: Self.keyIdDefault)
          result(["kind": "app_attest", "token": attestation.base64EncodedString(), "keyId": keyId])
        }
      }
    }
  }

  private static func unavailable(_ error: String) -> [String: Any] {
    ["kind": "unavailable", "error": error]
  }

  private static func code(_ error: Error?, _ step: String) -> String {
    if let dc = error as? DCError {
      return "\(step)_\(dc.code.rawValue)"
    }
    return "\(step)_error"
  }
}
