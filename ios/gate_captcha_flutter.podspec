Pod::Spec.new do |s|
  s.name             = 'gate_captcha_flutter'
  s.version          = '0.7.0'
  s.summary          = 'GateCaptcha for Flutter: App Attest for the one-tap check.'
  s.description      = <<-DESC
App attestation (Apple App Attest) for GateCaptcha's one-tap check.
                       DESC
  s.homepage         = 'https://github.com/lee3010/gate-captcha-flutter'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'GateCaptcha' => 'https://github.com/lee3010' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*'
  s.dependency 'Flutter'
  s.platform = :ios, '13.0'
  s.frameworks = 'DeviceCheck', 'CryptoKit'

  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'
  s.resource_bundles = { 'gate_captcha_flutter_privacy' => ['Resources/PrivacyInfo.xcprivacy'] }
end
