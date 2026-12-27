# Drafts

Code for Calm Probe that hasn't been built or tested on a Mac yet. Nothing here is used by the project. Each file moves into place once its test has been seen to fail and then pass, following [the plan](../docs/superpowers/plans/2026-12-27-calm-proof-test.md). This folder goes away when they've all moved.

Paused on 27 December 2026 in Task 1, because GitHub had no Macs free. The first run was cancelled by GitHub after 15 minutes ("capacity constraints"), and the second by hand.

To carry on:

1. Run the `Probe` workflow again. It should fail with "cannot find 'AddressInput' in scope".
2. Write `AddressInput`, then move `CalmProbe/Info.plist` and `scripts/make-app.sh` into `Probe/`.
3. Carry on with Tasks 2 to 6.

Only `scripts/build-bramble.sh` has been run from start to finish, on Linux. The Swift files have had a syntax check and nothing more.

Decisions made so far that differ from the plan:

- Work goes straight to `main`, as the project's owner asked.
- Tests also run on an Intel Mac, because it has its own queue.
- Building Bramble is its own workflow, `bramble.yml`, so the test and release workflows can share it.
- A website that the extension opens in a new tab loads in the page that's showing, because the app shows only one.
- The app's own test pages open through `ProbeWindowController.showPage(html:url:)`.
- `Info.plist` also allows web pages without HTTPS. The probe is a test browser, and Calm itself will warn first.
- The Mac app is zipped before it's passed between jobs, because GitHub's artifacts lose the permission to run it.
- Each release is numbered by its run (`probe-1`, `probe-2`), so it always matches the code it was built from.

Still to do in the drafts:

- `CalmProbe/ProbeWindowController.swift` doesn't show `ChecksPanel` in `panelContainer` yet.
- On the microphone test page, the app should allow the microphone itself, so that only the Mac's own question shows. Otherwise the web engine asks every time, which would hide whether the Mac remembers.
- `probe.yml` needs the Bramble, packaging and smoke-test steps.
- `ExtensionPopupWindow.usableFrame` needs a test for missing sizes.
