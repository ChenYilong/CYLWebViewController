Pod::Spec.new do |s|
  s.name         = "CYLWebViewController"
  s.version      = "1.3.9"
  s.summary      = "One-stop solution for WKWebView to support offline resource，ajax/fetch request and cookie sync issues."
  s.description  = <<-DESC
                   One-stop solution for WKWebView to support offline resource，ajax/fetch request and cookie sync issues
                   DESC

  s.homepage     = "https://github.com/ChenYilong/CYLWebViewController"
  s.license      = { :type => 'MIT', :file => 'LICENSE' }
  s.author             = { "Karosli" => "karosli1314@gmail.com" }
  s.platform     = :ios
  s.ios.deployment_target = "15.0"
  s.source       = { :git => "https://github.com/ChenYilong/CYLWebViewController.git", :tag => "#{s.version}" }

  s.subspec 'Core' do |sub|
    sub.source_files  = "CYLJSBridge/CYLJSBridge/**/*.{h,m}"
    sub.exclude_files = "CYLJSBridge/CYLJSBridge/Modules/Ajax/AjaxHook/**/*.{h,m}","CYLJSBridge/CYLJSBridge/Modules/Ajax/AjaxProtocolHook/**/*.{h,m}"
  end

  s.subspec 'AjaxHook' do |sub|
    sub.source_files  = "CYLJSBridge/CYLJSBridge/Modules/Ajax/AjaxHook/**/*.{h,m}"
    sub.resources = "CYLJSBridge/CYLJSBridge/JS/CYLJSBridgeAJAXHook.js"
    sub.dependency "CYLWebViewController/Core"
    sub.user_target_xcconfig = {
        'GCC_PREPROCESSOR_DEFINITIONS' => '$(inherited) CYLAjaxHook=1'
    }
    sub.pod_target_xcconfig = {
        'GCC_PREPROCESSOR_DEFINITIONS' => 'CYLAjaxHook=1'
    }
  end

  s.subspec 'AjaxProtocolHook' do |sub|
    sub.source_files  = "CYLJSBridge/CYLJSBridge/Modules/Ajax/AjaxProtocolHook/**/*.{h,m}"
    sub.resources = "CYLJSBridge/CYLJSBridge/JS/CYLJSBridgeAJAXProtocolHook.js"
    sub.dependency "CYLWebViewController/Core"
    sub.user_target_xcconfig = {
        'GCC_PREPROCESSOR_DEFINITIONS' => '$(inherited) CYLAjaxProtocolHook=1'
    }
    sub.pod_target_xcconfig = {
        'GCC_PREPROCESSOR_DEFINITIONS' => 'CYLAjaxProtocolHook=1'
    }
  end

  s.default_subspecs = 'AjaxProtocolHook'

  # [EN] Regression tests for the fixed upstream issues (docs/Issues.md).
  s.test_spec 'Tests' do |t|
    t.source_files = 'Tests/**/*.{h,m}'
    t.requires_app_host = true
  end
  s.frameworks = "WebKit", "UIKit", "UniformTypeIdentifiers"
  s.requires_arc = true

end
