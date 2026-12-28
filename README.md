# Calm

A quiet, private web browser for Mac. It needs macOS 15.4 or later.

**It's in its early stages, and not ready for daily use.** It has tabs, a sidebar with bookmarks, search, downloads and settings. It doesn't yet block ads or trackers, have the Focus switch, or work with Bramble or other extensions. Website data is kept only in memory, so every site signs you out when you quit Calm.

To try it, look on the [releases page](https://github.com/BakedToken/calm/releases) and follow the [checklist](Calm/CHECKLIST.md). To build it yourself, you need a Mac with Xcode 26 or later:

```bash
swift test --package-path Calm
```

```bash
Calm/scripts/make-app.sh 0.1 1 build
```

## What's where

- [`Calm/`](Calm): the browser
- [The design](docs/superpowers/specs/2026-12-27-mac-browser-design.md): what Calm will do, and why
- [The plan for the browser](docs/superpowers/plans/2026-12-28-calm-browser-core.md): what's being built, and in what order
- [`Probe/`](Probe): a throwaway test app that showed a password manager's extension can create and use passkeys inside an app like Calm ([how that went](docs/superpowers/plans/2026-12-27-calm-proof-test.md)). It includes [Bramble](https://github.com/bramble-sh/bramble)'s extension, [changed to ask for Touch ID](Probe/patches/bramble-touch-id.patch), and code adapted from [Nook](https://github.com/nook-browser/Nook), both GPL-3.0. It'll be deleted later.

## Licence

[GPL-3.0](LICENSE). You can use, change and share Calm, but versions you share must stay open under the same licence.
