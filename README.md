# Calm

A quiet, private web browser for Mac that blocks ads and tracking. It's in its early stages, and there's no browser to download yet.

The first step is done: **Calm Probe**, a small test app in [`Probe/`](Probe), showed that a password manager's extension can create and use passkeys inside an app like Calm. It's only for testing, and it'll be deleted later. Next comes the browser itself.

To try it, download it from the [releases page](https://github.com/BakedToken/calm/releases) and follow the [checklist](Probe/CHECKLIST.md). To build it yourself, you need a Mac with Xcode 26 or later, plus Node 22, Rust and wasm-pack 0.13.1 for Bramble:

```bash
Probe/scripts/build-bramble.sh
```

```bash
swift test --package-path Probe
```

```bash
Probe/scripts/make-app.sh 0.1 1 build
```

Calm Probe includes [Bramble](https://github.com/bramble-sh/bramble)'s extension, [changed to ask for Touch ID](Probe/patches/bramble-touch-id.patch), and code adapted from [Nook](https://github.com/nook-browser/Nook), both GPL-3.0.

- [The design](docs/superpowers/specs/2026-12-27-mac-browser-design.md): what Calm will do, and why
- [The plan for the browser](docs/superpowers/plans/2026-12-28-calm-browser-core.md): what's built next, and in what order
- [The proof test](docs/superpowers/plans/2026-12-27-calm-proof-test.md): how the test app was built, and how it went

## Licence

[GPL-3.0](LICENSE). You can use, change and share Calm, but versions you share must stay open under the same licence.
