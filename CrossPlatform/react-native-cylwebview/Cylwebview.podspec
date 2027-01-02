# [EN] Not installable with CocoaPods. The React Native CLI links an iOS library only when it finds a podspec; the code is the
#      Swift package in ios/.
# [CN] 不能用 CocoaPods 安装。React Native CLI 仅在找到 podspec 时才链接 iOS 库；代码是 ios/ 中的 Swift 包。
require 'json'
package = JSON.parse(File.read(File.join(__dir__, 'package.json')))

Pod::Spec.new do |s|
  s.name     = 'Cylwebview'
  s.version  = package['version']
  s.summary  = package['description']
  s.homepage = package['homepage']
  s.license  = package['license']
  s.authors  = 'ChenYilong'
  s.source   = { :git => 'https://github.com/ChenYilong/CYLWebViewController.git', :tag => s.version.to_s }
  s.platforms = { :ios => '17.0' }
  raise 'CYLWebViewController for React Native supports Swift Package Manager only (npx react-native spm).'
end
