# The iOS half of the touchque_flutter plugin for apps that use CocoaPods
# (Swift Package Manager is Flutter's default: ios/touchque_flutter/Package.swift).
# The Touchque pod comes from its Git repository; add to ios/Podfile, inside `target 'Runner' do`:
#   pod 'Touchque', :git => 'https://github.com/Touchque/touchque-ios.git', :tag => '1.0.0'
Pod::Spec.new do |s|
  s.name = 'touchque_flutter'
  s.version = '1.0.0'
  s.summary = 'Touchque Mobile SDK for Flutter: your own app approves for your users.'
  s.description = <<~DESC
    The iOS half of the touchque_flutter plugin. It passes calls and events between
    Dart and the Touchque iOS SDK (its TouchqueBridge), which does the work:
    end-to-end encrypted requests, Secure Enclave signed approvals and the drop-in
    SwiftUI approval screens.
  DESC
  s.homepage = 'https://touchque.com'
  s.license = { :type => 'MIT', :file => '../LICENSE' }
  s.author = { 'Touchque' => 'developer@touchque.com' }
  s.source = { :path => '.' }
  s.source_files = 'touchque_flutter/Sources/touchque_flutter/**/*.swift'
  s.dependency 'Flutter'
  # 1.0.x: the plugin is released together with the native SDK.
  s.dependency 'Touchque/Bridge', '~> 1.0.0'
  s.platform = :ios, '16.0'
  # Flutter.framework does not contain an i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.9'
end
