Pod::Spec.new do |s|
  s.name             = 'tactile_kit'
  s.version          = '0.1.8'
  s.summary          = 'Wrapper-first tactile micro-interactions, Core Haptics, and procedural micro-audio for Flutter.'
  s.description      = <<-DESC
Native iOS Core Haptics (CHHapticEngine) and zero-asset procedural micro-audio
(AVAudioEngine) engine for tactile_kit.
                       DESC
  s.homepage         = 'https://github.com/mrmayurgithub/tactile_kit'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'tactile_kit' => 'hello@tactilekit.dev' }
  s.source           = { :path => '.' }
  s.source_files     = 'tactile_kit/Sources/tactile_kit/**/*.swift'
  s.dependency 'Flutter'
  s.platform         = :ios, '13.0'
  s.frameworks       = 'CoreHaptics', 'AVFoundation', 'UIKit'
  s.resource_bundles = { 'tactile_kit_privacy' => ['tactile_kit/Sources/tactile_kit/PrivacyInfo.xcprivacy'] }

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'
end
