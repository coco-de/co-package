Pod::Spec.new do |s|
  s.name             = 'pencil_live_ink'
  s.version          = '0.1.0'
  s.summary          = 'Draws the Apple Pencil stroke in progress with PencilKit.'
  s.description      = <<-DESC
Draws the Apple Pencil stroke in progress with PencilKit over a Flutter view on
iPad, while the app keeps recording the stroke from Flutter pointer events.
                       DESC
  s.homepage         = 'https://github.com/coco-de/co-package/tree/main/packages/pencil_live_ink'
  s.license          = { :type => 'BSD-3-Clause', :file => '../LICENSE' }
  s.author           = { 'Cocode Inc.' => 'https://github.com/coco-de' }
  s.source           = { :path => '.' }
  s.source_files     = 'pencil_live_ink/Sources/pencil_live_ink/**/*.swift'
  s.resource_bundles = { 'pencil_live_ink_privacy' => ['pencil_live_ink/Sources/pencil_live_ink/PrivacyInfo.xcprivacy'] }
  s.dependency 'Flutter'
  s.frameworks       = 'PencilKit'
  s.platform         = :ios, '15.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'
end
