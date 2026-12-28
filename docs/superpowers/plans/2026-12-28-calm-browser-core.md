# Calm Browser Core Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A Mac browser you can open, look at and use: windows, a sidebar you can hide, tabs, one field for addresses and search, bookmarks, and settings.

**Architecture:** A new Swift package in `Calm/`. The library `CalmKit` holds everything, so tests can reach it. The program `Calm` only starts it. Windows, the toolbar and the address field use AppKit; the sidebar, suggestions, settings and problem pages use SwiftUI inside them. All pages share one in-memory website data store, so nothing about browsing is written to disk.

**Tech Stack:** Swift 6 toolchain (Swift 5 language mode), AppKit, SwiftUI, Observation, WebKit, XCTest, GitHub Actions.

**Spec:** `docs/superpowers/specs/2026-12-27-mac-browser-design.md`

**What this plan covers:** from the spec, "The window", "Address, search and tabs in one field", "Bookmarks", "Tabs", "When something goes wrong", and the General and About parts of "Settings". **Later plans, in this order:** blocking, encryption and privacy; Focus; extensions, Bramble and 1.0. Nothing here shows a switch, panel or menu item for something that isn't built yet.

## Global Constraints

- macOS 15.4 or later, on Apple silicon and Intel. Public Apple features only.
- Bundle ID `io.github.bakedtoken.browser`. The name shown is "Calm". The bundle ID and data folder never contain the name, so it can still change.
- Saved files live in `~/Library/Application Support/io.github.bakedtoken.browser/`. Only bookmarks and settings are saved. No addresses, titles, searches or tabs are written anywhere else.
- Every web view uses `Browser.dataStore`, which is `WKWebsiteDataStore.nonPersistent()`.
- The browser makes no network requests of its own. That rules out site icons, search suggestions and update checks.
- Default search is DuckDuckGo. Tabs not looked at for 12 hours close, on by default.
- Apple's fraud warning stays on until the blocking plan brings Calm's own lists.
- Don't import anything from `Probe/`.
- Licence GPL-3.0. Commit messages have no model names. No personal details in files, commits or logs.
- Words people read are short and plain, in sentence case, without exclamation marks. Every button has a VoiceOver label.
- There's no Mac here. "Run" means push to `main` and read the `Calm` workflow's result. Push the tests first and see them fail, then push the code.

## Review Focus

1. **A page that keeps opening dialogs or windows.** The person can always stop it and close the tab. (Task 8)
2. **Pasting `javascript:` or other odd text into the address field.** It never runs. It's searched for. (Task 2)
3. **A saved file that's damaged, or a disk that's full.** The old file is kept aside, never overwritten, and the browser says so. (Task 3)
4. **A download named like an existing file, or like `../../.zshrc`.** It lands in Downloads under a safe, unused name. (Task 8)
5. **The Mac slept for a day, or its clock was set back.** The tab on screen stays open, and a clock change closes nothing by mistake. (Task 7)

## File map

| Folder in `Calm/Sources/CalmKit/` | What it's for |
|---|---|
| `Address/` | `AddressInput`, `SearchEngine`, `Suggestions` |
| `Storage/` | `SavedFile`, `Settings`, `Bookmarks` |
| `Tabs/` | `BrowserTab`, `TabList`, `OldTabs`, `TypingWatcher` |
| `Page/` | `PageSetup`, `PageDelegate`, `PageDialogs`, `PageProblem`, `Downloads` |
| `Window/` | `BrowserWindowController`, `AddressBar`, `Sidebar`, `PageArea`, `MainMenu`, `SettingsWindow` |
| (top level) | `Browser` (what all windows share), `CalmApp` (the app delegate), `SmokeTest` |

---

### Task 1: An app that opens a page

**Files:**
- Create: `Calm/Package.swift`, `Calm/Info.plist`, `Calm/Sources/Calm/main.swift`, `Calm/Sources/CalmKit/{Browser,CalmApp,SmokeTest}.swift`, `Calm/Sources/CalmKit/Page/PageSetup.swift`, `Calm/scripts/make-app.sh`, `.github/workflows/calm.yml`
- Test: `Calm/Tests/CalmKitTests/PageSetupTests.swift`

**Interfaces:**
- Produces: `@MainActor @Observable public final class Browser { public init(folder: URL, now: @escaping () -> Date = Date.init); let dataStore: WKWebsiteDataStore }`; `enum PageSetup { static func configuration(for browser: Browser) -> WKWebViewConfiguration }`; `make-app.sh <version> <build> <output-folder>` as in `Probe/scripts/make-app.sh` (copy and adapt; universal, honours `SIGN_IDENTITY`).

- [ ] **Step 1: Write the failing tests**

```swift
func testNothingIsSavedByPages() {
    XCTAssertFalse(PageSetup.configuration(for: browser).websiteDataStore.isPersistent)
}
func testPagesShareSignIns() {
    let one = PageSetup.configuration(for: browser), two = PageSetup.configuration(for: browser)
    XCTAssertTrue(one.websiteDataStore === two.websiteDataStore)
}
func testPagesCantOpenWindowsByThemselves() {
    XCTAssertFalse(PageSetup.configuration(for: browser).preferences.javaScriptCanOpenWindowsAutomatically)
}
/// Many sites turn away browsers whose name doesn't end like this.
func testSitesSeeSafari() async throws {
    let agent = try await userAgent()
    XCTAssertNotNil(agent.range(of: #"Version/\d+(\.\d+)* Safari/605\.1\.15$"#, options: .regularExpression))
}
```

- [ ] **Step 2: Run them.** Expected: the build fails, `PageSetup` not found.
- [ ] **Step 3: Implement.** The version in `applicationNameForUserAgent` comes from `/Applications/Safari.app`'s `CFBundleShortVersionString`, or `26.0` if it can't be read. Element fullscreen is on. `Info.plist`: the bundle ID, `LSMinimumSystemVersion` 15.4, `LSFileQuarantineEnabled` true, `NSAllowsArbitraryLoadsInWebContent` true (until the encryption plan), `NSQuitAlwaysKeepsWindows` false, camera and microphone reasons, and `http`/`https` in `CFBundleURLTypes`, so Calm can be picked as the default browser in System Settings. It never asks to be.
- [ ] **Step 4: Add `calm.yml`.** On pushes that touch `Calm/**`: `macos-26-intel`, and `macos-15-intel` with `DEVELOPER_DIR=/Applications/Xcode_26.3.app`. By hand: also `macos-26` and `xcode-27`. Each runs `swift test --package-path Calm`, builds the app, checks its signature, and runs `Calm --smoke-test`, which opens `https://example.com`, waits up to 60 seconds for text, prints `SMOKE OK` and exits 0. On failure it prints `xctest` and `Calm` crash reports, as `probe.yml` does.
- [ ] **Step 5: Add a picture of the window.** On `macos-26-intel`, start the app, wait 15 seconds, run `screencapture -x`, shrink it with `sips -Z 1400 -s format jpeg -s formatOptions 60`, and print it as base64 between `PICTURE BEGIN` and `PICTURE END`. This is how the window can be looked at from here. Later tasks add pictures of what they build.
- [ ] **Step 6: Run.** Expected: 4 tests pass on both Macs, `SMOKE OK` on both, and the picture shows example.com in a window.
- [ ] **Step 7: Commit** `Start the browser: an app that opens a page`

### Task 2: Understand what's typed

**Files:**
- Create: `Calm/Sources/CalmKit/Address/{AddressInput,SearchEngine}.swift`
- Test: `Calm/Tests/CalmKitTests/AddressInputTests.swift`

**Interfaces:**
- Produces: `public enum AddressInput: Equatable { case nothing, address(URL), search(String); public init(_ typed: String) }`; `public enum SearchEngine: String, Codable, CaseIterable { case duckDuckGo, startpage, brave, google; var name: String; func url(for words: String) -> URL }`; `extension URL { var shownAddress: String }`

- [ ] **Step 1: Write the failing tests**

```swift
func testAddresses() {
    for (typed, url) in [
        ("wikipedia.org", "https://wikipedia.org"), ("  wikipedia.org/wiki/Tea ", "https://wikipedia.org/wiki/Tea"),
        ("http://example.com", "http://example.com"), ("localhost:3000", "https://localhost:3000"),
        ("192.168.1.1", "https://192.168.1.1"), ("münchen.de", "https://xn--mnchen-3ya.de"),
    ] { XCTAssertEqual(AddressInput(typed), .address(URL(string: url)!), typed) }
}
func testSearches() {
    for typed in ["tea", "how to cook rice", "what is node.js", "3.14", "user@example.com",
                  "javascript:alert(1)", "data:text/html,hi", "file:///etc/passwd"] {
        XCTAssertEqual(AddressInput(typed), .search(typed), typed)
    }
    XCTAssertEqual(AddressInput("  \n"), .nothing)
}
func testSearchKeepsEveryCharacter() {
    XCTAssertEqual(SearchEngine.duckDuckGo.url(for: "a&b c+d").absoluteString, "https://duckduckgo.com/?q=a%26b%20c%2Bd")
}
func testShownAddress() {
    XCTAssertEqual(URL(string: "https://www.wikipedia.org/wiki/Tea")!.shownAddress, "wikipedia.org")
    XCTAssertEqual(URL(string: "https://en.wikipedia.org")!.shownAddress, "en.wikipedia.org")
}
```

- [ ] **Step 2: Run them.** Expected: the build fails, `AddressInput` not found.
- [ ] **Step 3: Implement.** An address has no spaces or `@` and is one of: `http(s)://` with a host; a host with a dot whose last part starts with a letter; an IPv4 address; or `localhost`, each with an optional port and path. Everything else is a search. Search addresses: `https://duckduckgo.com/?q=`, `https://www.startpage.com/do/search?q=`, `https://search.brave.com/search?q=`, `https://www.google.com/search?q=`.
- [ ] **Step 4: Run.** Expected: PASS. **Step 5: Commit** `Tell addresses and searches apart`

### Task 3: Saved files, settings and bookmarks

**Files:**
- Create: `Calm/Sources/CalmKit/Storage/{SavedFile,Settings,Bookmarks}.swift`
- Modify: `Calm/Sources/CalmKit/Browser.swift`
- Test: `Calm/Tests/CalmKitTests/{SavedFileTests,BookmarksTests}.swift`

**Interfaces:**
- Produces:
  - `struct SavedFile<Value: Codable> { init(_ url: URL, empty: Value); func load() -> (value: Value, setAside: URL?); func save(_ value: Value) throws }`
  - `struct Settings: Codable, Equatable { var searchEngine = .duckDuckGo; var closesOldTabs = true; var hidesSidebar = false }`
  - `enum BookmarkItem: Codable, Equatable, Identifiable { case bookmark(Bookmark), folder(BookmarkFolder) }`, `struct Bookmark { let id: UUID; var title: String; var url: URL }`, `struct BookmarkFolder { let id: UUID; var name: String; var bookmarks: [Bookmark] }`
  - `@MainActor @Observable final class Bookmarks { private(set) var items: [BookmarkItem]; func add(title: String, url: URL); func addFolder(named: String); func rename(_ id: UUID, to: String); func delete(_ id: UUID); func move(_ id: UUID, toFolder: UUID?, at index: Int); func contains(_ url: URL) -> Bool }`
  - `Browser` gains `var settings: Settings` (saved when it changes), `let bookmarks: Bookmarks`, `var notice: Notice?`; `struct Notice: Equatable { let text: String; var file: URL? = nil }`

- [ ] **Step 1: Write the failing tests**

```swift
func testDamagedFileIsKeptAside() throws {
    try Data("{oops".utf8).write(to: url)
    let (value, setAside) = SavedFile(url, empty: Settings()).load()
    XCTAssertEqual(value, Settings())
    XCTAssertEqual(try String(contentsOf: XCTUnwrap(setAside), encoding: .utf8), "{oops")
    XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
}
func testSecondDamagedFileDoesntReplaceTheFirst() throws  // two loads of damaged files, two files set aside
func testMissingFileIsNotDamage() { XCTAssertNil(SavedFile(url, empty: Settings()).load().setAside) }
func testOlderFileGetsNewDefaults() throws {
    try Data(#"{"closesOldTabs": false}"#.utf8).write(to: url)
    let value = SavedFile(url, empty: Settings()).load().value
    XCTAssertEqual(value, Settings(closesOldTabs: false))
}
func testFailedSaveKeepsBookmarksAndSaysSo() throws {   // the folder is made read-only first
    browser.bookmarks.add(title: "Tea", url: tea)
    XCTAssertEqual(browser.bookmarks.items.count, 1)
    XCTAssertEqual(browser.notice?.text, "Bookmarks couldn't be saved. Check that your disk isn't full.")
}
func testBookmarksSurviveARestart()       // add, new Browser on the same folder, same items
func testFileIsReadable() throws          // indented JSON with "title" : "Tea" and an unescaped https://
func testMoveIntoAndOutOfAFolder()        // order and contents after move(_:toFolder:at:) both ways
func testDeletingAFolderDeletesItsBookmarks()
```

- [ ] **Step 2: Run them.** Expected: the build fails, `SavedFile` not found.
- [ ] **Step 3: Implement.** Files are `Settings.json` and `Bookmarks.json`, written atomically with `.prettyPrinted`, `.sortedKeys` and `.withoutEscapingSlashes`. A damaged file is renamed to `Bookmarks (damaged 2026-12-28 at 09.12.05).json`, with ` 2`, ` 3` added if that's taken. The notice then reads "Your bookmarks file was damaged, so Calm started a new one. The old file is still in its folder.", with the file set, so the window can offer Show in Finder (Task 5). Moving a folder into a folder isn't possible by type.
- [ ] **Step 4: Run.** Expected: PASS. **Step 5: Commit** `Save bookmarks and settings in readable files`

### Task 4: Tabs

**Files:**
- Create: `Calm/Sources/CalmKit/Tabs/{BrowserTab,TabList}.swift`
- Test: `Calm/Tests/CalmKitTests/TabListTests.swift`

**Interfaces:**
- Consumes: `Browser.dataStore`, `Browser.now`, `PageSetup.configuration(for:)`, `AddressInput`, `Settings.searchEngine`.
- Produces:
  - `@MainActor @Observable final class BrowserTab: Identifiable { let id: UUID; private(set) var webView: WKWebView?; var title: String; var url: URL?; var isLoading: Bool; var progress: Double; var canGoBack: Bool; var canGoForward: Bool; var connection: Connection; var lastSeen: Date; func open(_ url: URL); func goBack(); func goForward(); func reload(); func stop() }`; `enum Connection { case none, encrypted, notEncrypted }`
  - `@MainActor @Observable final class TabList { private(set) var tabs: [BrowserTab]; private(set) var selected: BrowserTab; init(browser: Browser); @discardableResult func open(_ url: URL?, inBackground: Bool = false, configuration: WKWebViewConfiguration? = nil) -> BrowserTab; func close(_ tab: BrowserTab); func select(_ tab: BrowserTab); func selectNext(); func selectPrevious(); func go(to typed: String); var onEmpty: () -> Void }`
  - `Browser.reopenTab(in: TabList)`, `Browser.closedTabs` (memory only, at most 50)

- [ ] **Step 1: Write the failing tests**

```swift
func testNewTabIsBlankAndSelected() { let tab = list.open(nil); XCTAssertNil(tab.webView); XCTAssertTrue(list.selected === tab); XCTAssertEqual(tab.title, "New tab") }
func testBackgroundTabOpensNextToTheCurrentOne()   // order [a, new, b], a still selected
func testClosingSelectsTheNeighbour()              // close the middle one: the next is selected; close the last one: the one before
func testClosingTheOnlyTabEmptiesTheWindow()       // onEmpty is called once
func testReopenBringsBackThePage() async throws    // open two pages in one tab, close, reopen: same URL, canGoBack is true
func testReopenWithNothingClosedDoesNothing()
func testBlankTabsArentReopened()
func testSelectingWrapsAround()
func testLeavingATabRecordsWhenItWasSeen()         // now = 10:00, select another: lastSeen == 10:00
func testTypedTextOpensOrSearches()                // "example.com" and "tea" give the two URLs from Task 2
func testConnection() async throws                 // simulated https page: .encrypted; http page: .notEncrypted; blank: .none
```

- [ ] **Step 2: Run them.** Expected: the build fails, `TabList` not found.
- [ ] **Step 3: Implement.** A tab makes its web view on the first `open`. Its properties follow the web view's through key-value observation. `ClosedTab` keeps the URL, title and `interactionState`. `.encrypted` needs an `https` URL and `hasOnlySecureContent`. Tests that load pages keep their `Browser` alive until the run ends, because WebKit stops the program when a process pool goes away while it's in use.
- [ ] **Step 4: Run.** Expected: PASS. **Step 5: Commit** `Add tabs`

### Task 5: The window

**Files:**
- Create: `Calm/Sources/CalmKit/Window/{BrowserWindowController,AddressBar,Sidebar,PageArea,MainMenu}.swift`
- Modify: `Calm/Sources/CalmKit/{Browser,CalmApp}.swift`
- Test: `Calm/Tests/CalmKitTests/{BrowserWindowTests,MainMenuTests}.swift`

**Interfaces:**
- Consumes: `TabList`, `Browser.settings.hidesSidebar`, `Browser.notice`.
- Produces: `@MainActor final class BrowserWindowController: NSWindowController { let tabs: TabList; let addressBar: AddressBar; init(browser: Browser); func toggleSidebar(_:); func focusAddress(_:) }`; `Browser.windows: [BrowserWindowController]`, `Browser.openWindow(_ url: URL? = nil)`, `Browser.frontWindow`; `final class AddressBar: NSView { var text: String; var onReturn: (String) -> Void; var onTyping: (String) -> Void }`; `enum MainMenu { static func make() -> NSMenu }`

- [ ] **Step 1: Write the failing tests**

```swift
func testToolbarOrder() { XCTAssertEqual(shownItems(window), [.toggleSidebar, .back, .forward, .address]) }
func testHiddenSidebarIsRemembered()               // hide it, new Browser on the same folder, new window: hidden
func testNewTabPutsTheCursorInTheAddressField()
func testAddressShowsTheSiteUntilClicked()         // "wikipedia.org"; after focusAddress the whole address, all selected
func testEscapeBringsTheAddressBack()
func testReturnOpensThePageAndLeavesTheField()
func testClosingTheLastTabClosesTheWindow()
func testWindowsShareBookmarksButNotTabs()
func testWindowsArentRestored() { XCTAssertFalse(window.isRestorable) }
func testLinkFromAnotherAppOpensInANewTab()        // application(_:open:) with one window open, and with none
func testShortcuts() {
    for (key, title) in ["⌘T": "New Tab", "⌘N": "New Window", "⌘W": "Close Tab", "⇧⌘W": "Close Window",
        "⇧⌘T": "Reopen Closed Tab", "⌘L": "Open Location…", "⌘D": "Add Bookmark", "⌃⌘S": "Hide Sidebar",
        "⌘R": "Reload Page", "⌘[": "Back", "⌘]": "Forward", "⌃⇥": "Show Next Tab", "⌃⇧⇥": "Show Previous Tab",
        "⌘F": "Find…", "⌘+": "Zoom In", "⌘-": "Zoom Out", "⌘0": "Actual Size", "⌘P": "Print…", "⌘,": "Settings…"]
    { XCTAssertEqual(menuTitle(for: key), title, key) }
}
```

- [ ] **Step 2: Run them.** Expected: the build fails, `BrowserWindowController` not found.
- [ ] **Step 3: Implement.** `NSSplitViewController` with a standard sidebar item and `PageArea`; `NSToolbar` in the unified style with the address centred. The address field has a lock (or "Not secure"), a reload/stop button and a thin progress line. The sidebar has Bookmarks and Tabs headings, one-line titles that shorten with "…" and show in full as a tooltip, a close button on the row under the pointer, and it scrolls. A blank tab shows nothing. `notice` shows as one line above the page with a close button, and Show in Finder if it has a file. `testShortcuts` above is the final list. Leave out Add Bookmark, Find, zoom, Print and Settings until the tasks that build them (6 and 9).
- [ ] **Step 4: Run.** Expected: PASS on both Macs. Look at the pictures: light, dark, sidebar hidden, and 30 tabs with long titles. They should match the drawing in the spec.
- [ ] **Step 5: Commit** `Add the window, sidebar and toolbar`

### Task 6: Suggestions and bookmarks in the window

**Files:**
- Create: `Calm/Sources/CalmKit/Address/Suggestions.swift`, `Calm/Sources/CalmKit/Window/SuggestionList.swift`
- Modify: `Calm/Sources/CalmKit/Window/{AddressBar,Sidebar,MainMenu}.swift`
- Test: `Calm/Tests/CalmKitTests/{SuggestionsTests,SidebarTests}.swift`

**Interfaces:**
- Consumes: `Bookmarks`, `TabList`, `AddressBar.onTyping`.
- Produces: `struct Suggestion: Equatable { enum Kind { case tab(UUID), bookmark }; let kind: Kind; let title: String; let url: URL }`; `enum Suggestions { static func matches(_ typed: String, tabs: [(id: UUID, title: String, url: URL)], bookmarks: [Bookmark]) -> [Suggestion] }`

- [ ] **Step 1: Write the failing tests**

```swift
func testMatchesWordStartsAndSites()     // "tea" finds "Green Tea" and tea.example; not "steam"
func testIgnoresCaseAndAccents()         // "cafe" finds "Café"
func testTabsComeFirstWithoutRepeats()   // a page that's both an open tab and a bookmark is listed once, as a tab
func testAtMostSix()
func testNothingTypedShowsNothing()
func testArrowThenReturnOpensTheSuggestion()    // a tab suggestion switches to that tab, a bookmark opens in this one
func testReturnWithoutArrowUsesWhatWasTyped()   // a suggestion is never chosen by itself
func testAddBookmarkUsesThePagesTitle()         // ⌘D twice on the same page adds it once
func testBookmarkMenu()                         // right-click: Open in New Tab, Rename, Delete; background: New Folder
```

- [ ] **Step 2: Run them.** Expected: the build fails, `Suggestions` not found.
- [ ] **Step 3: Implement.** The list is a borderless child window under the address field that never takes the keyboard. Bookmarks open in the current tab, or with ⌘ in a background tab. Dragging reorders them and moves them in and out of folders. Renaming happens in the row.
- [ ] **Step 4: Run.** Expected: PASS, and pictures of the open list and of a folder. **Step 5: Commit** `Add suggestions and bookmarks`

### Task 7: Old tabs close by themselves

**Files:**
- Create: `Calm/Sources/CalmKit/Tabs/{OldTabs,TypingWatcher}.swift`
- Modify: `Calm/Sources/CalmKit/{Browser,Tabs/BrowserTab}.swift`
- Test: `Calm/Tests/CalmKitTests/OldTabsTests.swift`

**Interfaces:**
- Consumes: `BrowserTab.lastSeen`, `TabList.selected`, `Settings.closesOldTabs`, `Browser.now`.
- Produces: `BrowserTab.hasTyping: Bool`; `enum OldTabs { static let limit: TimeInterval = 12 * 60 * 60; @MainActor static func close(in browser: Browser) async }`

- [ ] **Step 1: Write the failing tests**

```swift
func testClosesAfterTwelveHours() async      // lastSeen 12 h 1 min ago closes; 11 h 59 min stays
func testTabOnScreenStays() async            // the selected tab of every window, after 3 days
func testClockSetBackClosesNothing() async   // lastSeen is in the future
func testSwitchedOffClosesNothing() async
func testTabPlayingSoundStays() async throws // a looping sound made in the page, started with playback allowed without a click
func testTabWithTypingStays() async throws   // a real key press in a text box; a value set by the page's own script doesn't count
func testTypingIsForgottenOnANewPage() async throws
func testClosedTabCanBeReopened() async
```

- [ ] **Step 2: Run them.** Expected: the build fails, `OldTabs` not found.
- [ ] **Step 3: Implement.** Check every 5 minutes, when the Mac wakes and when Calm comes to the front. Sound comes from `requestMediaPlaybackState`. `TypingWatcher` is a script in its own content world in every frame. It reports trusted `input` events, never what was typed, and forgets them on submit or a new page.
- [ ] **Step 4: Run.** Expected: PASS. **Step 5: Commit** `Close tabs that haven't been looked at for 12 hours`

### Task 8: When a page wants something, or goes wrong

**Files:**
- Create: `Calm/Sources/CalmKit/Page/{PageDelegate,PageDialogs,PageProblem,Downloads}.swift`
- Modify: `Calm/Sources/CalmKit/{Tabs/BrowserTab,Window/PageArea,Window/BrowserWindowController}.swift`
- Test: `Calm/Tests/CalmKitTests/{PageDelegateTests,DownloadsTests,PageProblemTests}.swift`

**Interfaces:**
- Consumes: `TabList.open(_:inBackground:configuration:)`.
- Produces: `protocol PageDialogs { func alert(_:from:) async; func confirm(_:from:) async -> Bool; func ask(_:default:from:) async -> String?; func chooseFiles(several: Bool, folders: Bool) async -> [URL]?; func mayOpenOtherApp(_ name: String, from: String) async -> Bool }`; `struct PageProblem: Equatable { let title, detail: String; let failedURL: URL?; init(_ error: any Error, url: URL?) }`; `BrowserTab.problem: PageProblem?`; `@Observable final class Downloads { private(set) var items: [Download]; static func safeName(_ suggested: String, in folder: URL) -> URL }`

- [ ] **Step 1: Write the failing tests**

```swift
func testNewWindowLinkOpensATabThatKnowsItsOpener() async throws   // window.opener isn't null, same window
func testCommandClickOpensInTheBackground()
func testPageCantOpenTabsWithoutAClick() async throws
func testSecondDialogOffersToStop() async throws    // from the second in a row: "Don't show more from this page"; then none until a new page
func testClosingATabAnswersItsDialogs() async       // no answer is left waiting
func testOtherAppsAreAskedAbout() async             // mailto: asks; no: nothing opens; javascript: and file: never ask or open
func testCameraIsAskedAboutPerSite()                // the decision is .prompt
func testDownloadNames() {
    XCTAssertEqual(name("../../.zshrc"), "zshrc"); XCTAssertEqual(name("report.pdf"), "report 2.pdf")  // report.pdf exists
    XCTAssertEqual(name(""), "Download"); XCTAssertEqual(name("a/b:c.txt"), "a-b-c.txt")
}
func testDownloadIsMarkedAsFromTheInternet() async throws          // com.apple.quarantine is set
func testUnknownSiteIsExplained() async throws {                   // https://nothing.invalid
    XCTAssertEqual(tab.problem?.title, "Calm can't find nothing.invalid")
}
func testCertificateProblemOffersNoWayPast()
func testStoppingIsNotAProblem()                    // NSURLErrorCancelled and WebKit's "frame load interrupted"
func testCrashedPageCanBeReloaded() async throws    // webViewWebContentProcessDidTerminate: title "This page stopped working", Try again reloads
```

- [ ] **Step 2: Run them.** Expected: the build fails, `PageProblem` not found.
- [ ] **Step 3: Implement.** Dialogs are sheets that name the site. Problem pages have a title, one plain sentence and Try again, plus "Search for …" when a typed address wasn't found. Titles: "Calm can't find SITE", "You're not connected to the internet", "SITE took too long to answer", "Calm can't be sure this is really SITE", and otherwise "This page didn't open". Downloads go to the Downloads folder. A safe name has `/` and `:` turned into `-`, no dots or dashes at the start, and a number added if it's taken. A button at the right of the toolbar appears with the first download and shows name, progress, Cancel and Show in Finder. The list is only in memory.
- [ ] **Step 4: Run.** Expected: PASS, and a picture of a problem page. **Step 5: Commit** `Handle dialogs, downloads and pages that don't open`

### Task 9: Settings, find, zoom and print

**Files:**
- Create: `Calm/Sources/CalmKit/Window/{SettingsWindow,FindBar}.swift`
- Modify: `Calm/Sources/CalmKit/Window/{MainMenu,PageArea}.swift`
- Test: `Calm/Tests/CalmKitTests/{SettingsWindowTests,FindBarTests}.swift`

**Interfaces:**
- Consumes: `Browser.settings`, `Bookmarks`. Produces: `Browser.showSettings()`, `FindBar`.

- [ ] **Step 1: Write the failing tests**

```swift
func testChoosingAnEngineChangesTheNextSearch()
func testSettingsWindowOpensOnce()
func testFindSaysWhenThereAreNoMatches() async throws    // "No matches"
func testEscapeClosesFind()
func testZoomStaysWithinLimits()                         // 50% to 300%, ⌘0 returns to 100%
```

- [ ] **Step 2: Run them.** Expected: the build fails, `SettingsWindow` not found.
- [ ] **Step 3: Implement.** General: search engine; "Close tabs I haven't looked at for 12 hours". About: version, links to the code and the releases page, Open Software Update, and "Security fixes for web pages come with macOS updates." Find uses `WKWebView.find(_:configuration:)`, with ⌘G and ⇧⌘G for next and previous. Print uses `printOperation(with:)`.
- [ ] **Step 4: Run.** Expected: PASS, and pictures of both settings sections. **Step 5: Commit** `Add settings, find, zoom and print`

### Task 10: Prove nothing is left behind, and make the first download

**Files:**
- Create: `Calm/scripts/check-nothing-left.sh`, `.github/workflows/calm-release.yml`, `Calm/CHECKLIST.md`
- Modify: `Calm/Sources/CalmKit/CalmApp.swift`, `.github/workflows/calm.yml`, `README.md`

**Interfaces:**
- Consumes: everything above. Produces: `Calm --visit <url>`, which opens the page in a normal window, searches for the same marker, opens and closes a tab, then quits.

- [ ] **Step 1: Write the check.** `check-nothing-left.sh <app>` runs `--visit "https://example.com/?calm-marker-7391"`, then looks for `calm-marker-7391` in file names and contents under the bundle ID's folders in `~/Library/{WebKit,Caches,HTTPStorages,Cookies,Application Support,Saved Application State,Preferences,Containers}` and in `$TMPDIR`. It exits 1 and lists any file it finds.
- [ ] **Step 2: See it catch something.** Run it once in the workflow against a build that uses `WKWebsiteDataStore.default()`. Expected: exit 1, naming a file under `WebKit` or `Caches`. Then go back to the real build.
- [ ] **Step 3: Run it on the real app.** Expected: `NOTHING LEFT`, exit 0, on both Macs.
- [ ] **Step 4: Add the release workflow and checklist.** Started by hand. Like `probe-release.yml`: a universal app, a draft marked as a pre-release, pictures, and the same `apple-silicon` job. One version only, `0.1`, build = run number. The release notes and README say what's missing: no ad blocking, Focus or Bramble yet, and every site signs you out when Calm quits. The checklist takes about 15 minutes: open, sidebar, tabs, search, bookmarks after a restart, a download, a video in full screen, light and dark, and one of the person's everyday sites.
- [ ] **Step 5: Run the release workflow, look at the pictures, and give the user the link and the checklist.**
- [ ] **Step 6: Commit** `Check that nothing is left behind, and add the first download`

---

## Left out on purpose

- Site icons in the sidebar, because fetching them would be extra requests.
- Sign-in boxes for old-style password-protected pages (HTTP authentication), pinned tabs, tab groups, tab dragging and bookmark import. None is in the spec.
- Falling back from HTTPS. An address typed without `http://` opens with HTTPS, and a site that doesn't offer it shows a problem page. The warning with "continue this once" is in the next plan.
- The permanent signing certificate. It has to be kept as a secret on GitHub, which needs the user, and it's part of preparing 1.0. Until then the Mac may ask about the camera and microphone again after an update.
