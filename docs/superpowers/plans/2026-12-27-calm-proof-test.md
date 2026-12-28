# Calm Proof Test Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a small test app, "Calm Probe", that shows on the user's own Mac whether Bramble can create and use a passkey inside an app like Calm, and whether four smaller risky parts work.

**Architecture:** A Swift package in `Probe/` with a library (`ProbeKit`) and a thin AppKit app (`CalmProbe`). GitHub builds Bramble's extension from source on Linux, then builds, tests and packages the app on a Mac. The app loads the extension through `WKWebExtensionController`.

**Tech Stack:** Swift (AppKit, WebKit), Swift Package Manager, GitHub Actions, Bramble's extension (pnpm, Vite, Rust to WebAssembly).

**Spec:** `docs/superpowers/specs/2026-12-27-mac-browser-design.md`, step 1 of "Order of work"

## What comes after

This plan covers only the proof test, because its result decides whether the rest goes ahead. If passkeys work, these get their own plans, in order:

1. Browser core: window, sidebar, tabs, bookmarks, address field
2. Blocking, encrypted connections and privacy
3. Focus
4. Extensions with Bramble, then the 1.0 release

`Probe/` is throwaway. It's deleted when plan 4 is done, and nothing in later plans may import it.

## Global Constraints

- macOS 15.4 or later. Built with Xcode 27, on GitHub's `xcode-27` machine, which runs macOS 27. Every test also runs on `macos-26` and `macos-26-intel`, and all must pass. The probe is for Apple silicon only.
- Public Apple features only, no private ones.
- Licence: GPL-3.0. Code adapted from Nook keeps its GPL-3.0 notice and names Nook.
- Bundle ID for the probe: `dev.calm.probe`. It's separate from Calm's final ID, which isn't chosen yet.
- Bramble is pinned to commit `749e5f44c6f0c4fe9f42e049a30fafda294a5aa5` of `https://github.com/bramble-sh/bramble`.
- The repository is public. Never commit the user's name, email, computer details or test results that identify them. Commit as `Claude <noreply@anthropic.com>`.
- The user tests with a new, throwaway Bramble vault and made-up logins only.
- Text shown to the user is plain English, sentence case.
- Nothing can be compiled in the Linux session. "Push" means commit, push to `main` (the user asked for this, with no pull request), and run `gh run watch --exit-status`. The commit message at the end of each task is for its last push; earlier ones say what they add, such as "Add failing address tests".

## Review Focus

1. The app is quit and reopened: Bramble's vault and passkeys are still there. (Task 3, `testStorageSurvivesReload`)
2. The person closes Bramble's window halfway through a passkey: the site shows an error instead of waiting forever. (Task 6, checklist step 6, by hand, because it needs a real vault)
3. The lookup check runs with no internet: it says "Couldn't check", not "Not encrypted". (Task 5)
4. The encrypted lookup setting was never approved: the check says "Not encrypted" and never claims otherwise. (Task 5)
5. An address is typed without `https://`, or with stray spaces: it still opens. (Task 1, `testAddsHTTPS` and `testTrimsSpaces`)

## Files

```
LICENSE, README.md
.github/workflows/probe.yml          builds Bramble, tests and packages the app
Probe/Package.swift
Probe/Info.plist
Probe/scripts/build-bramble.sh       pinned Bramble build into Probe/Extensions/Bramble
Probe/scripts/make-app.sh            assembles and signs CalmProbe.app
Probe/Sources/ProbeKit/
  ExtensionHost.swift                loads the extension, answers its requests
  ProbeWindowModel.swift             the window and tabs as the extension sees them
  ExtensionPopupWindow.swift         a real window for the extension's own pages
  AddressInput.swift                 typed text to URL
  LookupCheck.swift, DNSProfile.swift
Probe/Sources/CalmProbe/
  main.swift, ProbeWindowController.swift, ChecksPanel.swift
Probe/Tests/ProbeKitTests/           one test file per ProbeKit file that has tests
Probe/CHECKLIST.md                   what the user does, step by step
```

---

### Before Task 1

- [x] The user has approved this plan and created a public GitHub project named `calm`. The session can push to it.
- [x] Copy the design and this plan into the project, as the first commit on `main`.

### Task 1: A Mac app that GitHub can build

**Files:** Create `LICENSE`, `README.md`, `.gitignore`, `Probe/Package.swift`, `Probe/Info.plist`, `Probe/scripts/make-app.sh`, `Probe/Sources/ProbeKit/AddressInput.swift`, `Probe/Sources/CalmProbe/main.swift`, `Probe/Tests/ProbeKitTests/AddressInputTests.swift`, `.github/workflows/probe.yml`

**Interfaces:**
- Produces: `public enum AddressInput { public static func url(from text: String) -> URL? }`
- Produces: `make-app.sh <version> <build> <output-folder>`, which reads `SIGN_IDENTITY` (default `-`) and writes `<output-folder>/CalmProbe.app`

- [ ] **Step 1: Create the package and failing test.** `Package.swift` uses tools version 6.0, platform `.macOS("15.4")`, Swift language mode 5, targets `ProbeKit`, `CalmProbe` and `ProbeKitTests`.

```swift
func testAddsHTTPS() { XCTAssertEqual(AddressInput.url(from: "webauthn.io")?.absoluteString, "https://webauthn.io") }
func testTrimsSpaces() { XCTAssertEqual(AddressInput.url(from: "  webauthn.io \n")?.absoluteString, "https://webauthn.io") }
func testKeepsScheme() { XCTAssertEqual(AddressInput.url(from: "http://example.com")?.absoluteString, "http://example.com") }
func testRejectsWords() { XCTAssertNil(AddressInput.url(from: "two words")); XCTAssertNil(AddressInput.url(from: "")) }
```

- [ ] **Step 2: Write `probe.yml`.** Runs on pushes to `main` that touch `Probe/**` or the workflow, with `permissions: contents: read`. Job `mac` runs on `xcode-27`, `macos-26` and `macos-26-intel` (a matrix): checkout, `swift test --package-path Probe`, `Probe/scripts/make-app.sh 0.1 1 build`, and, on `xcode-27` only, upload `build` as an artifact.
- [ ] **Step 3: Push. Expected:** `mac` fails at `swift test` with "cannot find 'AddressInput' in scope".
- [ ] **Step 4: Implement `AddressInput.url(from:)`.** Trim whitespace, return nil for empty text or text with inner spaces, and add `https://` when there's no `http` or `https` scheme.
- [ ] **Step 5: Write `main.swift`, `Info.plist` and `make-app.sh`.**
  - The app opens one 1100 × 760 window titled "Calm Probe" with a `WKWebView` showing `https://webauthn.io`.
  - `Info.plist`: ID `dev.calm.probe`, name `CalmProbe`, minimum system `15.4`, principal class `NSApplication`, `NSMicrophoneUsageDescription` = "Lets the test page check microphone permission."
  - `make-app.sh` runs `swift build -c release`, fills in the version and build, copies `Probe/Extensions/Bramble` to `Contents/Resources/Bramble` if it exists, and signs with `codesign --force --sign "$SIGN_IDENTITY"`.
- [ ] **Step 6: Push. Expected:** `mac` passes, `codesign --verify --strict build/CalmProbe.app` succeeds as a workflow step, and the artifact contains `CalmProbe.app`.
- [ ] **Step 7: Commit** as "Add a test app that GitHub builds on a Mac".

### Task 2: Build Bramble's extension from source

**Files:** Create `Probe/scripts/build-bramble.sh`. Modify `.github/workflows/probe.yml`, `.gitignore` (add `Probe/Extensions/`).

**Interfaces:**
- Produces: the folder `Probe/Extensions/Bramble` with `manifest.json`, `background.js`, `options.html`, `popup.html`, `webauthn-inpage.js` and `webauthn-bridge.js` at its top level

These commands were run on Linux on 27 December 2026 and produced a working 9.9 MB `dist-safari`.

- [ ] **Step 1: Write the script.** It fetches the pinned commit into a temporary folder, then runs, in this order (the two `wasm-pack` builds must not run at the same time on a fresh machine, because they clash over a shared cache):

```bash
npx -y pnpm@12.29.0 install --frozen-lockfile --filter '@vault/platform-extension...'
(cd packages/core-rust && wasm-pack build --target web --out-dir ../../clients/extension/public/wasm -- --locked)
(cd packages/core-rust && wasm-pack build --target web --out-dir ../../clients/extension/public/wasm-scrub --out-name file_scrub -- --locked --no-default-features --features scrub-wasm)
(cd clients/extension && TARGET=safari npx vite build)
```

  It copies `clients/extension/dist-safari` and Bramble's `LICENSE` into `Probe/Extensions/Bramble`, and exits with an error if any file listed under Produces is missing.
- [ ] **Step 2: Add job `bramble`** on `ubuntu-latest`: Node 22, `cargo install wasm-pack --version 0.13.1 --locked`, the script, then upload the folder as artifact `bramble-safari`. Cache the finished folder, keyed on the script's hash, so later runs skip the build. `mac` now needs `bramble` and downloads the artifact to `Probe/Extensions/Bramble` before testing.
- [ ] **Step 3: Push. Expected:** both jobs pass, and `CalmProbe.app/Contents/Resources/Bramble/manifest.json` exists, checked by a workflow step.
- [ ] **Step 4: Commit** as "Build Bramble's extension from a pinned version".

### Task 3: Load Bramble and prove a page can reach it

**Files:** Create `ExtensionHost.swift`, `ProbeWindowModel.swift`, `ExtensionPopupWindow.swift` and `ExtensionHostTests.swift`

**Interfaces:**

```swift
@MainActor public final class ExtensionHost: NSObject, WKWebExtensionControllerDelegate {
    public static let scheme = "safari-web-extension"
    public init(storeID: UUID)
    public let controller: WKWebExtensionController
    public private(set) var context: WKWebExtensionContext?
    public let window: ProbeWindowModel
    public func load(from folder: URL) async throws
    public func unload() throws
    public func makePageWebView() -> WKWebView            // also adds a tab to `window`
    public func makeExtensionPageWebView(path: String) -> WKWebView
    public var showPopup: ((WKWebExtension.Action) -> Void)?
}
@MainActor public final class ProbeWindowModel: NSObject, WKWebExtensionWindow {
    public weak var nsWindow: NSWindow?
    public private(set) var tabs: [ProbeTab]
}
@MainActor public final class ProbeTab: NSObject, WKWebExtensionTab { public let webView: WKWebView }
```

Decisions the code must follow:
- **The scheme matters.** Bramble decides which browser it's in from its page address: `safari-web-extension:` means Apple's engine, and anything unknown is treated as Chrome. Call `WKWebExtension.MatchPattern.registerCustomURLScheme(scheme)` once, then set `uniqueIdentifier` to `calm-bramble` and `baseURL` to `safari-web-extension://calm-bramble/` before loading.
- **Permissions:** grant everything in `requestedPermissions`, and all hosts. This is a test app. Calm itself will ask.
- **Storage:** `WKWebExtensionController.Configuration(identifier: storeID)`, with `defaultWebsiteDataStore` and the page configuration's store both `WKWebsiteDataStore(forIdentifier: storeID)`. Set `webViewConfiguration` before creating the controller, then set that configuration's `webExtensionController`.
- **Announce windows and tabs** with `didOpenWindow` and `didOpenTab`. Without a tab, Bramble refuses passkey requests.
- **Extension pages** must use `context.webViewConfiguration`; no other web view can load them. Don't replace a popup's `navigationDelegate`.
- **`openNewWindowUsing`** opens `ExtensionPopupWindow` for the extension's own addresses. Bramble uses this to unlock. Adapt Nook's file of the same name, including its handling of missing (NaN) sizes. `openNewTabUsing` opens a page tab, or the same popup window for the extension's own addresses.

- [ ] **Step 1: Write the failing tests.** Each uses a new `storeID` and the folder in `BRAMBLE_DIR`, defaulting to `Probe/Extensions/Bramble`. A missing folder fails with "Run Probe/scripts/build-bramble.sh first". Pages load with `loadSimulatedRequest` for `https://probe.test/`, so no internet is needed. JavaScript runs through `callAsyncJavaScript` in the `.page` world.

```swift
func testLoadsWithoutErrors()          // context.isLoaded; loadBackgroundContent() doesn't throw; context.errors is empty; baseURL.scheme == "safari-web-extension"
func testPasskeyCallsAreReplaced()     // "return CredentialsContainer.prototype.create.toString().includes('[native code]')" is false
func testBackgroundAnswersThePage()    // see below
func testStorageSurvivesReload()       // browser.storage.local.set({probe: 1}) from options.html, unload(), new host with the same storeID, get returns 1
```

`testBackgroundAnswersThePage` goes through the page, Bramble's scripts and its background:

```swift
// 1. In the page: this is false, because Bramble's passkeys are off by default
"return await PublicKeyCredential.isUserVerifyingPlatformAuthenticatorAvailable()"
// 2. In options.html: the reply's ok is true
"return await browser.runtime.sendMessage({type: 'PASSKEY_PROVIDER_SET_ENABLED', payload: {enabled: true}})"
// 3. In the page again: now true
```

- [ ] **Step 2: Push. Expected:** fails with "cannot find 'ExtensionHost' in scope".
- [ ] **Step 3: Implement the three files.**
- [ ] **Step 4: Push. Expected:** all tests pass. Two fallbacks, each used only if its cause is confirmed in the log:
  - If the scheme can't be registered, keep the default `webkit-extension` scheme, and have `build-bramble.sh` replace `safari-web-extension:` with `webkit-extension:` in Bramble's `browser-name.ts` and `affordance.ts`.
  - If scripts aren't added to simulated pages, serve the page from `python3 -m http.server` on `localhost` instead.
- [ ] **Step 5: If `testBackgroundAnswersThePage` still fails after both fallbacks, stop** and report to the user. Passkeys can't work without it.
- [ ] **Step 6: Commit** as "Load Bramble and check that pages can reach it".

### Task 4: Make the app usable

**Files:** Create `ProbeWindowController.swift`. Modify `main.swift`.

**Interfaces:**
- Consumes: `ExtensionHost`, `AddressInput.url(from:)`
- Produces: `ProbeWindowController(host: ExtensionHost)` with `func open(_ url: URL)` and `let panelContainer: NSView`

- [ ] **Step 1: Build the window.** Toolbar with back, forward, an address field and a "Bramble" button. The page fills the left, with a 280-point `panelContainer` on the right. The Bramble button calls `context.performAction(for:)`, and `showPopup` shows the action's `popupPopover` from that button.
- [ ] **Step 2: Handle links that open a new window** (`createWebViewWith`) by loading them in the same page.
- [ ] **Step 3: Use a fixed `storeID`,** `C0A1F00D-0000-4000-8000-000000000001`, so the vault survives restarts. If Bramble fails to load, the window says "Bramble didn't load" with the error, instead of staying blank.
- [ ] **Step 4: Add a `--smoke-test` option** that opens the window, waits until the page and Bramble's `popup.html` have loaded, prints `SMOKE OK`, and quits with code 0, or 1 after 60 seconds. A new job, `smoke`, on `macos-26`, downloads the app built on `xcode-27` and runs it this way. **Expected:** `SMOKE OK`.
- [ ] **Step 5: Push, check every job passes, and commit** as "Add an address bar and Bramble button".

### Task 5: The smaller checks

**Files:** Create `DNSProfile.swift`, `LookupCheck.swift`, `ChecksPanel.swift`, `DNSProfileTests.swift` and `LookupCheckTests.swift`

**Interfaces:**

```swift
public enum DNSProfile { public static func quad9() throws -> Data }
public enum LookupResult: Equatable {
    case encrypted, notEncrypted, unknown
    public init(domainProtocol: URLSessionTaskMetrics.DomainResolutionProtocol?, failed: Bool)
    public var text: String
}
public enum LookupCheck { public static func run() async -> LookupResult }
```

- [ ] **Step 1: Write the failing tests.**

```swift
func testProfile() throws {
    let root = try XCTUnwrap(PropertyListSerialization.propertyList(from: DNSProfile.quad9(), format: nil) as? [String: Any])
    XCTAssertEqual(root["PayloadType"] as? String, "Configuration")
    XCTAssertEqual(root["PayloadScope"] as? String, "System")
    let item = try XCTUnwrap((root["PayloadContent"] as? [[String: Any]])?.first)
    XCTAssertEqual(item["PayloadType"] as? String, "com.apple.dnsSettings.managed")
    let dns = try XCTUnwrap(item["DNSSettings"] as? [String: Any])
    XCTAssertEqual(dns["DNSProtocol"] as? String, "HTTPS")
    XCTAssertEqual(dns["ServerURL"] as? String, "https://dns.quad9.net/dns-query")
    XCTAssertEqual(dns["ServerAddresses"] as? [String], ["9.9.9.9", "149.112.112.112", "2620:fe::fe", "2620:fe::9"])
}
func testLookupResults() {
    XCTAssertEqual(LookupResult(domainProtocol: .https, failed: false).text, "Encrypted")
    XCTAssertEqual(LookupResult(domainProtocol: .tls, failed: false).text, "Encrypted")
    XCTAssertEqual(LookupResult(domainProtocol: .udp, failed: false).text, "Not encrypted")
    XCTAssertEqual(LookupResult(domainProtocol: .tcp, failed: false).text, "Not encrypted")
    XCTAssertEqual(LookupResult(domainProtocol: .unknown, failed: false).text, "Couldn't check")
    XCTAssertEqual(LookupResult(domainProtocol: nil, failed: false).text, "Couldn't check")
    XCTAssertEqual(LookupResult(domainProtocol: .https, failed: true).text, "Couldn't check")
}
```

- [ ] **Step 2: Push. Expected:** fails with "cannot find 'DNSProfile' in scope".
- [ ] **Step 3: Implement both.** `LookupCheck.run()` requests `https://on.quad9.net/` with an ephemeral `URLSession` and reads `domainResolutionProtocol` from the last transaction's metrics.
- [ ] **Step 4: Build `ChecksPanel`,** one button each, with its result beneath it:
  - "Open passkey test site": opens `https://webauthn.io`
  - "Save lookup settings file": saves `Calm Probe lookups.mobileconfig` through a save panel
  - "Check lookups": shows `LookupResult.text`
  - "Send a test notification": asks permission, then sends "Time to lock in again". Shows "Allowed" or the exact error
  - "Open login test page": a page with username and password fields, loaded for `https://probe.test/login`
  - "Open microphone test page": a page whose button calls `getUserMedia({audio: true})` and shows "Allowed" or "Refused". The web view answers `.prompt` to `requestMediaCapturePermissionFor`
- [ ] **Step 5: Push, check every job passes, and commit** as "Add checks for lookups, notifications, passwords and permissions".

### Task 6: A download and a checklist

**Files:** Create `Probe/CHECKLIST.md` and `.github/workflows/probe-release.yml`. Modify `README.md`.

- [ ] **Step 1: Write the release workflow,** started by hand (`workflow_dispatch`), with `permissions: contents: write`. It makes one temporary self-signed code-signing certificate, builds version A (0.1, build 1) and version B (0.2, build 2), and signs both with it. The certificate is deleted when the job ends and is never saved.
- [ ] **Step 2: Check the signatures match.** `codesign -d -r-` must print the same requirement for A and B, and the workflow fails if not. This is what lets a Mac treat B as an update of A.
- [ ] **Step 3: Zip each with `ditto -c -k --keepParent`** and publish both as pre-release `probe-1`, titled "Calm Probe (test only)".
- [ ] **Step 4: Write `CHECKLIST.md`** in plain English, about 20 minutes long, with a space for each result:
  1. Download version A, move it to Applications, and open it. Allow it in System Settings, under Privacy & Security.
  2. Click Bramble and make a new vault with a made-up password. Don't connect it to a real one.
  3. In Bramble's settings, under Passkeys, turn on "Use Bramble for passkeys".
  4. Open the passkey test site, type a made-up name, and choose Register, then Authenticate. **This is the test that matters most.**
  5. Quit, reopen, unlock Bramble, and choose Authenticate again with the same name.
  6. Lock Bramble, choose Authenticate, and close Bramble's window without unlocking. The site should show an error, not hang.
  7. On the login test page, save a made-up login in Bramble and fill it.
  8. On the same page, right-click the password field. Note whether AutoFill offers Passwords.
  9. Send a test notification, and note what appears.
  10. Check lookups, save the settings file, approve it in System Settings, and check again.
  11. Allow the microphone in version A. Replace it with version B, and note whether it asks again.
  12. Clean up: remove the lookup setting in System Settings under Device Management, if it isn't wanted, and delete the app.
- [ ] **Step 5: Push, then start the release workflow. Expected:** `probe-1` has both zip files. Commit as "Add test downloads and a checklist".

### Task 7: The user's test, and the decision

- [ ] **Step 1: Give the user the download link and the checklist,** and wait for their results.
- [ ] **Step 2: Act on the results.**

| Check | If it fails |
|---|---|
| Steps 4 and 5, passkeys | Look for a fix with superpowers:systematic-debugging. If there isn't one, **stop and go back to the user** before building anything else |
| Step 6, closing Bramble's window | Report it to Bramble's makers. Doesn't block Calm |
| Step 7, saving and filling | Same as passkeys: fix it, or go back to the user |
| Step 8, Apple Passwords | Passwords from Apple are copied and pasted |
| Step 9, notifications | Focus messages appear inside Calm only |
| Step 10, encrypted lookups | Try the file without `PayloadScope`. If it still fails, drop it from 1.0 and tell the user |
| Step 11, update permissions | The README warns that updates may ask again |

- [ ] **Step 3: Record the outcomes in the design,** without details that identify the user, then write the browser core plan.

---

## How it went

Finished on 28 December 2026. **Every check passed by hand, so Calm is being built.** Bramble on macOS 27 is the one thing not checked, because GitHub had no free Macs with it. It has to pass before the extensions are built.

**Found and fixed on the way**
- Bramble's screen stayed empty when it opened before its background had started.
- macOS 26 stopped Bramble's background after 30 seconds, even while it waited for a click.
- An unlocked Bramble used a passkey after one click. Touch ID now comes first, for passkeys, logins, cards and Bramble's own window.

**Decisions made along the way, and what each costs**
- Work went straight to `main`, as asked. Commits with failing tests show in the history.
- Quick test rounds ran on an Intel Mac only, because Apple silicon Macs were rarely free. The Apple silicon check was done by hand instead.
- The downloads were built with Xcode 26.6, not 27, for the same reason.
- One app for both Apple silicon and Intel. The download is slightly bigger.
- The test app allows pages without HTTPS and gives Bramble every permission. Calm won't.
- Downloads are numbered drafts, checked before anyone else can see them. Old drafts have to be deleted by hand.
- Fixes to wording, licence notices and workflows had no failing test first.
- Touch ID is asked for even straight after typing the vault password. That's one extra touch after a restart.
- Names and addresses can be filled in without Touch ID, because they aren't sign-ins. Someone at an unlocked Mac could do that.
- Bramble is changed by a patch when it's built. The patch has to be redone when Bramble changes, unless its makers take it.
- Smaller things the reviewer noticed and left alone: Bramble's keyboard shortcut and desktop link, pop-up messages from pages, recovery after a crash, ⌘W, focus after closing Bramble, and workflows that name actions by version tag.

**Small problems left alone, because this app is thrown away**
- If Bramble's background never started, its window would stay blank without a message. This was never seen.
- The app reports that it opened Bramble's window even if there was none to show.
