# CYLWebViewController for Swift Package Manager (source mirror)

This repository is a **source mirror** of [ChenYilong/CYLWebViewController](https://github.com/ChenYilong/CYLWebViewController),
made for Swift Package Manager (SwiftPM). It holds `Package.swift`, the library in `Sources/`, its `Tests/`, the `LICENSE` and the agent skills (`docs/skills/`, `.agents/skills/`, `.claude-plugin/`),
so adding it to a project downloads the Swift package, not the Android, Flutter, React Native, HarmonyOS and Mini Program sources of the whole repository. Do not edit it: every file is replaced when the mirror is
synced (`scripts/sync-spm-mirror.sh` in the source repository). Issues and pull requests belong to the source repository.

This copy: branch `@BRANCH@`, source commit `@SHA@`.

```swift
dependencies: [
    .package(url: "https://github.com/ChenYilong/CYLWebViewController-Swift.git", revision: "<a tag or commit of this mirror>"),
],
targets: [
    .target(name: "YourApp", dependencies: [
        .product(name: "CYLWebViewController", package: "CYLWebViewController-Swift"),
    ]),
]
```

Use `revision:` (a tag name works, for example `1.101.2`), not `from:`: this package depends on packages by revision, and SwiftPM refuses a version-resolved package with revision-based dependencies. iOS 17 or later; Swift tools 6.1 (Xcode 16.3) or later. The optional product `CYLWebViewControllerCronet` adds the Cronet binary (about 20 MB); leave it out unless you need it.

## Integrate with the agent skills

The skill in `docs/skills/` of this tag tells your coding agent how to integrate CYLWebViewController and keep to its rules. Use the same tag for the library and the skill.

1. **Install the skill (Claude Code):**

   ```sh
   claude plugin marketplace add ChenYilong/CYLWebViewController-Swift#<a tag of this mirror>
   claude plugin install cylwebviewcontroller-skills@cylwebviewcontroller
   ```

   Restart the session. Other agents: copy `docs/skills/` from the same tag into your project.
2. **Add the package** with the Swift snippet above (`revision:` set to the same tag), and set the app's deployment target to iOS 17 or later.
3. **Ask the agent**, naming the skill (Claude Code shows it as `/cylwebviewcontroller-skills:cyl-integrate-webview`):

   | Task | Skill | Example request |
   | --- | --- | --- |
   | Add the library through SwiftPM | `cyl-integrate-webview` | "Use cyl-integrate-webview to add CYLWebViewController to my app through SwiftPM." |
   | Write a JSBridge module | `cyl-integrate-webview` | "Use cyl-integrate-webview: write a JSBridge module that the page calls." |
   | Turn the Ajax hook on, narrow the allowed origins | `cyl-integrate-webview` | "Use cyl-integrate-webview to turn the Ajax hook on and allow only my own origins." |
   | Put a browser tab, search field, tag list and loading HUD around the web view | `cyl-integrate-webview` | "Use cyl-integrate-webview to compose a browser tab with a search field around the web view." |
   What the agent should do, in order (checked against the code on 2026-12-16 at source commit `a8194f9`; nothing was built or run):

   1. Add the package (snippet above) and `import CYLWebViewController`. The product `CYLWebViewControllerCronet` is optional and adds the Cronet binary.
   2. At launch: set the custom user agent and the pool's web view configuration, then `CYLWebViewPool.sharedInstance().enqueueWebView(with: CYLWebView.self)`.
   3. In the view controller: dequeue a `CYLWebView`, add it to the view, `let engine = CYLJSBridgeEngine.bridge(for: webView)`, and **keep `engine` in a property** (the web view holds it weakly). Call `bridge(for:)` again after every dequeue: a web view that enters the pool loses its engine and user scripts.
   4. Set `engine.allowedOriginRules` to your own origins. The default `["*"]` lets every page and frame use the bridge.
   5. Register a module: a static `moduleName()` and methods with the selector `<method>:params:responseCallback:`.
   6. Optional: `engine.config.enableAjaxHook = true` (off by default) so the page's requests are sent natively.
   7. Build once on a Mac, then run the checklist in the skill: `window.CYLJSBridge` exists, `CYLJSBridgeReady` fires, `call` gets its callback, a page outside the origin rules is refused.

   Known limits: with the default `WKWebView.cylAllowsPrivateWebKitAPI = false` the pool does not hand out a web view that has shown a page again. A library that publishes versions cannot depend on this package yet (it depends on packages by revision). Flutter and React Native wrappers in the source repository work on Android only.
4. **Update:** when you move to a new tag of the library, move the skill with it: `claude plugin marketplace update cylwebviewcontroller`, then `claude plugin update cylwebviewcontroller-skills@cylwebviewcontroller`.

The maintainer skills in `.agents/skills/` (examples, page load lifecycle, tab bar) are the source repository's own development rules; they are in the mirror but the plugin does not load them. The skill is guidance for an agent, written from reading the source; check what an agent does against the headers and the source repository's README.
