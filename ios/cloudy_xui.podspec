#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint cloudy_xui.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'cloudy_xui'
  s.version          = '0.0.1'
  s.summary          = 'The iOS side of cloudy_xui: native controls and Liquid Glass.'
  s.description      = <<-DESC
The iOS plugin of the cloudy_xui Flutter package: UIKit controls, bars and
Liquid Glass surfaces hosted as platform views.
                       DESC
  s.homepage         = 'https://github.com/uwuclxdy/cloudy_xui'
  s.license          = { :type => 'All rights reserved', :file => '../LICENSE' }
  s.author           = 'uwuclxdy'
  s.source           = { :path => '.' }
  s.source_files = 'cloudy_xui/Sources/cloudy_xui/**/*'
  s.dependency 'Flutter'
  s.platform = :ios, '15.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'

  # If your plugin requires a privacy manifest, for example if it uses any
  # required reason APIs, update the PrivacyInfo.xcprivacy file to describe your
  # plugin's privacy impact, and then uncomment this line. For more information,
  # see https://developer.apple.com/documentation/bundleresources/privacy_manifest_files
  # s.resource_bundles = {'cloudy_xui_privacy' => ['cloudy_xui/Sources/cloudy_xui/PrivacyInfo.xcprivacy']}
end
