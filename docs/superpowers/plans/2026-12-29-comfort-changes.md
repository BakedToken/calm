# Changes after the first try: plan

**Goal:** find with count and highlights, ⌘S and a hover sidebar, themes, video that fills the window.
**Spec:** ../specs/2026-12-29-comfort-changes-design.md
**Execution:** in the session, one test commit then one code commit per task. Tests run on GitHub's Macs
through the Calm workflow's `replay` input. macOS 15.4 or later, public API only.

## Review focus
- A match only inside a frame or a PDF: find still jumps to it, without a count.
- A page asking to fill the screen with no click or key press: refused.
- Switching tab or following a link while a video fills the window: the window goes back.
- ⌘S while the sidebar is showing only because of the pointer: it stays open.
- A settings file from before themes: loads with the System theme.

## Tasks
1. **Find.** `Page/FindScript.swift`, `FindBar.find(backwards:)` shows "n of m". Tests: `FindBarTests`.
2. **Sidebar.** ⌘S; `Settings.revealsSidebarOnHover`; `BrowserWindowController.pointerMoved(to:)`.
   Tests: `MainMenuTests`, `BrowserWindowTests`.
3. **Themes.** `Storage/Theme.swift`, `Settings.theme`, window, sidebar and blank tab. Tests: `ThemeTests`.
4. **Video fills the window.** `Page/FullScreenFill.swift`, `BrowserTab.fillsWindow`,
   `PageWebView.lastTouched`, `BrowserWindowController.toggleScreen`. Tests: `FullScreenTests`.
