# Calm, a quiet and private browser for Mac: design

Date: 27 December 2026
Status: approved on 27 December 2026
Name: Calm (working name; the bundle ID leaves the name out, so the name can still change without losing anyone's data)

Items marked **(my call)** were filled in by the designer, not asked for. Change any of them.

## What it's for

A browser for one person's daily use on a Mac that:

- blocks ads and tracking,
- stays out of the way so it's easier to get work done,
- keeps browsing private, and
- is open source, so other people can read, use, change and share it.

## Goals

1. Very little on screen besides the page, and it looks like an Apple app.
2. Ads and trackers are blocked from the first launch, with nothing to set up.
3. Focus is strict: once switched on, it can't be switched off from inside the browser until the time you set is over.
4. Browsing leaves as little behind as possible, on the Mac and on websites.
5. Passkeys work, through a password manager.
6. No account is needed to use it.
7. The code is small and clear enough for someone new to understand and change.

## Not goals

- iPhone or iPad, for now.
- Syncing between devices.
- A built-in password manager. Calm works with a separate one.
- Passkeys stored in Apple Passwords, and hardware security keys. Apple allows these only for browsers from a registered organization that it has reviewed.
- Tor or a VPN inside Calm. See "What comes from which browser".
- Connecting to the Forest app. No supported way to do this was found.
- Blocking every ad. Ads served from the same place as the content can get through, mainly YouTube video ads and sponsored posts.

## What would make it a failure

- It sends information about your browsing to its makers or anyone else.
- It fills up with features, such as news, AI or suggestions.
- Focus can be ended early.
- It says something is private or blocked when it isn't.

## Order of work

1. **Proof test.** A bare test app that loads Bramble's extension and creates and uses a passkey on the user's Mac. It also tests the other risky parts listed in the builder's notes. If passkeys fail here, stop and go back to the user before building anything else.
2. **The browser:** everything under "How it works" except extensions.
3. **Extensions, with Bramble fully working.** Calm 1.0 is ready only when this is done.
4. **After 1.0, with its own design:** 1Password, Bitwarden and wider extension support.

## Approaches considered

| Approach | For | Against |
|---|---|---|
| **1. New browser on Apple's web engine (chosen)** | Small; looks like a Mac app; engine security fixes come with macOS updates | Extensions take real work |
| 2. Start from Nook, an existing open source Mac browser | Ad blocking and extensions already work | About 96,000 lines, built around features that weren't asked for |
| 3. Chrome's engine | Widest extension support | Large, less Mac-like, and security updates would have to be released constantly |
| 4. Calm as an add-on layer over regular Firefox | Apple's own passkeys, stronger privacy, extensions from day one | Not its own app; looks less like Apple |
| 5. Own app on Firefox's engine | Stronger privacy, own name | Every Firefox security update would have to be rebuilt and released |

The user chose approach 1. After passkeys became a requirement, approach 4 was recommended, and the user chose to keep Calm its own app.

---

## How it works

### The window (chosen: layout C, a sidebar you can hide)

```
┌───────────────────────────────────────────────────────────┐
│ ● ● ●  ▯  ‹  ›        [ 🔒 wikipedia.org ]        ◷ 18:42 │
├──────────────┬────────────────────────────────────────────┤
│ Bookmarks    │                                            │
│  Mail        │                                            │
│  Calendar    │               the page                     │
│              │                                            │
│ Tabs         │                                            │
│  Deep work   │                                            │
│  Notes       │                                            │
│              │                                            │
│ Focus  (on)  │                                            │
└──────────────┴────────────────────────────────────────────┘
```

- **Toolbar:** sidebar button, back, forward, address field, and the Focus timer. The timer shows only during a session.
- **Sidebar:** bookmarks on top, open tabs below, the Focus switch at the bottom. The sidebar button or ⌃⌘S hides it, and the browser remembers the choice.
- It uses Apple's standard buttons, fonts, colours and sidebar style, and follows the Mac's light or dark mode.
- A new tab is blank, with the address field ready to type in.
- Several windows can be open. All of them share bookmarks and Focus. **(my call)**

### Address, search and tabs in one field

- ⌘L or a click selects it.
- Typing an address opens it. Typing anything else searches with DuckDuckGo.
- While typing, it lists matching open tabs and bookmarks from this Mac only. Nothing typed is sent anywhere until Return is pressed.
- Settings lets you choose another search engine. **(my call)**

### Bookmarks

- ⌘D adds the current page. Drag to reorder, right-click to rename or delete.
- Folders, one level deep. **(my call)**
- Bookmarks are saved in a plain, readable file on this Mac. **(my call)**
- Importing from another browser isn't in 1.0. **(my call)**

### Tabs

- A tab that hasn't been looked at for 12 hours closes. This is on by default, with a switch in settings.
- Never closed automatically: the tab on screen, a tab playing sound, and a tab with something typed into a form where that can be detected. **(my call)**
- Tabs close whether or not the Mac was asleep: only time since last viewed counts. **(my call)**
- ⇧⌘T reopens a closed tab until the browser quits. **(my call)**

### Focus

**Switching it on**
- Focus is a switch in the sidebar. Turning it on opens a small panel: work length (default 25 minutes), break length (default 5 minutes) and number of rounds (default 4, at most 8). **(rounds are my call)**
- The panel shows when the session will end, and says it can't be switched off before then. Pressing Start begins it. Cancel leaves Focus off, so one stray click can't lock someone in. **(my call)**

**While it's on**
- The switch is locked until the whole session is over, breaks included. There's no stop button.
- During work, sites on the distracting-sites list don't open. Ones already open are covered by a calm page showing the time left, and their sound stops.
- During breaks, those sites open normally.
- **When a break ends, the listed sites lock again by themselves, and a message pops up: "Time to lock in again."** The sites lock straight away, without waiting for a click. The message appears in the browser, and as a Mac notification if the Mac allows them for Calm.
- The list and the times are locked too, although sites can still be added.
- Quitting the browser or restarting the Mac doesn't end the session, and time keeps counting while it's closed.
- When the last work period ends, Focus switches itself off and says the session is done. **(my call)**

**The list**
- It lives in settings. Adding `youtube.com` covers all of its subdomains.
- Listed sites are also blocked inside other pages, such as a YouTube video in an article. The rest of that page still works. **(my call: otherwise it would be a loophole)**

**Limits, stated on the start panel:** it can't block other browsers or apps. It isn't protected against someone who edits the browser's files or changes the Mac's clock.

### Blocking ads and tracking

- On from the first launch, using public blocklists that ship with the app, so it works before any download.
- Lists update weekly from their publishers. A failed update keeps the old lists.
- It blocks ad and tracker requests, hides the empty spaces left behind, blocks cross-site cookies, and removes tracking codes from links.
- Some lists cover known malware and phishing sites. These update daily, because such sites change fast. **(my call)**
- **Video ads and sponsored posts:** Apple's blocking tool can't handle these alone, so Calm also uses the small page scripts that public blocklists provide, and is tested on YouTube. This may work only partly and can break when sites change. The README says plainly what gets through. **(my call)**
- **Per-site switch:** if blocking breaks a site, turn it off for that site only. That choice is remembered until changed.

### Encrypted connections

- Every site is opened over HTTPS. If a site doesn't support it, a warning appears before anything is sent, with a choice to go back or continue this once.
- **Site-name lookups:** before opening a site, a Mac asks a server for its address, normally unencrypted. Apple's web engine doesn't encrypt this by itself, and the known workaround inside an app lets some lookups slip out.
  - So the browser offers a one-time Mac setting instead. You pick a provider (Quad9, Cloudflare or Mullvad), and the browser prepares Apple's standard settings file, which you approve in System Settings.
  - It covers the whole Mac, not just this browser. It can be removed in System Settings at any time.
  - It's optional, offered on first launch and in settings. A Check now button tests whether it's working, and makes a request to the provider only when clicked. The browser never claims lookups are encrypted when they aren't.
  - It hides only the lookup. The network can often still see which site you connect to, though not the page or what you do there. The browser says so.
  - Some people have reported trouble installing these files on macOS 26.1 and 26.2, so this must be tested early, on the user's Mac. If it can't be made to work, this feature is dropped from 1.0 and the user is told.

### Privacy

- **On quit:** history, cookies, caches and other site data are erased, except for sites marked "stay signed in". If the browser crashes, the clean-up happens at the next launch.
- **Tabs aren't restored** at the next launch, because that would mean keeping a record of them. **(my call)**
- **"Stay signed in"** is a switch for each site. It keeps that site's cookies and data, but not its history. It applies to the whole domain: staying signed in to `mail.google.com` keeps data for all of `google.com`, and the panel shows that wider name. Cookies that normally vanish on quit are saved too, for these sites only.
- Downloads stay in the Downloads folder, but the browser's list of them is erased.
- Camera and microphone are refused unless you allow them for that site. Location works the same way on macOS 27 or later, and is always refused on 15 and 26.
- Websites can't send notifications. Apple doesn't offer this to browsers like this one, and it suits a focus browser.
- **Forget everything now:** one menu item closes all tabs and erases the same data straight away. It can't be used to escape Focus. **(my call, from DuckDuckGo's Fire Button)**
- It tells sites not to sell or share your data (the Global Privacy Control signal). macOS 27 sends it in full. On 15 and 26 it works only in part: pages can read it, but it isn't sent with every request.
- **Fingerprinting:** sites can recognise a device by small details such as its screen, sound and graphics. Calm hides or scrambles the common ones using DuckDuckGo's open source protections. This is weaker than Brave, and Calm doesn't claim otherwise.
- **Cookie pop-ups:** Calm answers "reject" for you on sites where it can, using DuckDuckGo's open source tool. **(my call)**
- **Apple's built-in fraud warning is off,** because it checks sites with an outside service. The bundled malware and phishing lists offer some protection, but catch fewer brand-new scam sites. A setting turns Apple's version on, and says what each choice means. **(my call)**
- **The browser's own network requests** are blocklist updates, a weekly check for updates to extensions you've added, and the lookup check when you click it. There are no analytics, crash reports, accounts or automatic update checks. **(update checks are my call)**

### Extensions

- You add extensions one at a time, from a file or from Calm's short list of tested ones. At 1.0, that list is Bramble. **(my call)**
- Before adding one, you see in plain words what it asks for. It starts with no access, and you choose the sites it can see, or all sites. A password manager needs all sites to be useful.
- Calm can't promise that an extension won't misuse a site it's allowed to read, and says so.
- Each extension's button sits at the right of the toolbar and can be hidden.
- Other extensions can be added but may not work.

### Passwords and passkeys

- Bramble's extension fills and saves passwords, and creates and uses passkeys.
- **Touch ID comes first, every time.** Before a passkey is used or saved, before a saved login or card is filled in, and before Bramble's window opens while the vault is unlocked, the Mac asks for Touch ID. If Touch ID can't be used, it asks for the Mac's password. Cancelling means nothing is handed over. **(the user's requirement, added 28 December 2026)**
- **Sign-in pages start empty, and nothing appears until you click.** Calm and Bramble never put anything in a sign-in box by themselves. Clicking the username, email or password box opens a small pop-up next to it, below or above, with the logins and passkeys saved for that site. Choosing one asks for Touch ID, and only then are the details entered. **(the user's requirement, added 28 December 2026)**
  - A page that puts the cursor in the box by itself doesn't open the pop-up. Only a click does.
  - Opening a website from inside Bramble doesn't fill in the login either.
  - Some websites remember a username themselves and show it again. Calm erases that when it quits, except for sites marked "stay signed in". Until then, the website may still show it.
- The vault locks whenever Calm quits.
- Passkeys already saved in Apple Passwords don't work in Calm. For each site, the user creates a new one in Bramble, or uses Safari for that site.
- When a site asks for a passkey and no password manager is set up, Calm explains this instead of letting the sign-in fail silently.
- Apple Passwords can be opened from the Mac's right-click menu in a password box, under AutoFill.

### This site

Clicking the lock in the address field opens a small panel:

```
wikipedia.org
Connection is encrypted

Block ads and trackers     [on]
Stay signed in             [off]   (all of wikipedia.org)
Camera, microphone…        Ask
```

### Settings

One small window with these sections: General (search engine, automatic tab closing), Focus (sites, lengths), Privacy (sites you stay signed in to, blocking exceptions, site-name lookups, fraud warning), Extensions (add, remove, which sites each can see) and About (version, a link to the code and to new versions).

### When something goes wrong

- A page that won't load shows a short, plain explanation and a Try again button.
- If a saved file is damaged, the browser sets it aside, starts fresh for that file only, and says so. A damaged Focus file ends the session rather than locking someone out for good.

---

## What comes from which browser

| Browser | What Calm takes | Limits |
|---|---|---|
| Brave | Fingerprinting protection | Weaker than Brave's |
| DuckDuckGo | Private search, cookie pop-up rejection, erase everything, Global Privacy Control | |
| Firefox | Tracker blocking, cross-site cookie blocking | |
| LibreWolf | No usage reporting at all, data erased on quit | |
| Waterfox | Encrypted site-name lookups | Through a one-time Mac setting |
| Mullvad Browser | Tracking codes removed, strict defaults | It hides people by making every user look identical. That can't be combined with a small new browser, extensions or signing in |
| Tor Browser | An "Open in Tor Browser" menu item, if it's installed **(my call)** | The Tor Project strongly advises against using Tor in any other browser |
| Vivaldi | Nothing built in | Its VPN is Proton's service and needs an account. A separate VPN app works alongside Calm |

---

## Open source

- **Licence:** GPL-3.0. Anyone may use, change and share it, but shared changes must stay open under the same licence. It also allows reusing Nook's extension code. The catch: this could complicate a future iPhone App Store version.
- **Home:** a public GitHub repository, which needs a free GitHub account.
- **For contributors:** a README in plain language, a guide to building and contributing, a map of the code, and a list of the outside code and blocklists used, with their licences.
- **Building:** GitHub's own Macs build and test every change, and produce the download. Nobody needs Xcode just to use the browser.
- **Installing:** the app isn't registered with Apple, so the Mac blocks it at first. The person allows it once in System Settings, under Privacy & Security, and possibly again after an update. The Mac may also ask again about the camera and microphone after updates. The README explains this with pictures. A $99-a-year Apple account would remove this step later.
- **Updating:** download the new version from GitHub by hand.

## Requirements

- macOS 15.4 or later, on Apple silicon and Intel Macs. Everything in this design works on all of these, except where macOS 27 is mentioned.
- **Security fixes come from Apple.** Calm uses the web engine that's part of macOS, so installing macOS updates is what fixes its security holes. As of December 2026, Apple is fixing macOS 15, 26 and 27.
- Calm supports only versions that Apple still fixes. When Apple stops fixing one, a later Calm release drops it and says so beforehand. **(my call)**
- Settings has a button that opens the Mac's Software Update, and the README explains why it matters. **(my call)**
- GitHub's Macs test on macOS 15, 26 and 27.

## How we'll know 1.0 is done

Checked by automatic tests on GitHub's Macs where possible, and by hand on the user's Mac for the rest:

1. On first launch without setup, a page of standard ad-blocking tests shows known ad and tracker requests blocked.
2. After visiting several sites and quitting, no history, cookies or site data remain, except for sites marked "stay signed in", which stay signed in.
3. During a Focus session, listed sites stay blocked through quitting, reopening and restarting the Mac, and open during breaks.
4. A site without HTTPS shows the warning before anything is sent.
5. A tab last viewed over 12 hours ago closes, and doesn't when the setting is off.
6. With the browser open and no pages loaded, the only requests it makes are blocklist updates, extension updates, and the lookup check when clicked.
7. With the site-name setting installed, lookups go to the chosen provider, encrypted.
8. With Bramble added, a passkey can be created and used on webauthn.io and on one of the user's real accounts, and a password can be saved and filled.
9. The user can download, open and use it without Xcode or any account.
10. On a sign-in page with a saved login, the boxes stay empty and no pop-up shows until a box is clicked. Choosing a login fills it in only after Touch ID, and cancelling fills in nothing.
11. Once Focus is on, the switch can't be turned off until the session is over. When a break ends, listed sites lock by themselves and "Time to lock in again" appears.
12. The browser runs on macOS 15 and 26, on Apple silicon and Intel.

## Notes for the builder

Facts checked on 27 December 2026:

- Public Apple features only, no private ones, so macOS updates are less likely to break the browser and newcomers can follow the code. **(my call)**
- Written in Swift with SwiftUI and AppKit where needed, using the system `WKWebView`. Minimum version 15.4, built for both Apple silicon and Intel. Use Xcode 27, so macOS 27 features can be used where present.
- `WKWebExtension` and `WKWebExtensionController` (macOS 15.4+) load extensions. Nook's extension code is about 8,500 lines and includes workarounds worth reusing (GPL-3.0).
- Bramble's `docs/safari-port.md` reports saving, filling, passkeys and sync working in Safari 27.2 on macOS 27.2 on 22 December 2026. It hasn't been tested in a new app like Calm, or on macOS 26. `chrome.offscreen` may be missing on macOS 26; Bramble's Firefox build doesn't need it. Its Safari build isn't released, so it may have to be built from source.
- DuckDuckGo's `content-scope-scripts` (Apache-2.0) covers audio, battery, canvas, hardware and screen-size fingerprinting. Its `autoconsent` (MPL-2.0) handles cookie pop-ups. Both must run without contacting DuckDuckGo.
- `preferredHTTPSNavigationPolicy` with `userMediatedFallbackToHTTP` gives the HTTPS warning behaviour.
- `WKContentRuleListStore` does the network blocking. Brave's `adblock-rust` (MPL-2.0) converts public lists into its format. Nook (GPL-3.0) does it this way, in 30,000-rule pieces.
- WebKit evaluates each rule list on its own, so an exception in one list can't undo a block in another.
- `WKWebsiteDataStore` can remove data site by site, which "stay signed in" relies on.
- `com.apple.dnsSettings.managed` settings files can be installed by hand on macOS.
- `globalPrivacyControlEnabled` and the public location permission method need macOS 27. On 15 and 26, DuckDuckGo's `gpc` script can set the page signal, but not the request header. Website notifications have no public method.
- Data records are grouped by registrable domain, and session-only cookies aren't written to disk, so "stay signed in" must save and restore those itself.
- Proof test, on the user's Mac: Bramble with passkeys, installing the DNS settings file (try `PayloadScope` set to System), notifications from an unregistered app, the right-click AutoFill menu for Apple Passwords in a `WKWebView`, and signing builds with a stable self-signed certificate so the Mac recognises updates.
- The proof test passed on 28 December 2026: creating and using a passkey, using it after a restart, saving and filling a password, and Touch ID before a passkey or password is used. So did the smaller checks: a cancelled passkey gives the site a clear error, notifications appear, the settings file for encrypted lookups can be installed and works, and Apple Passwords opens from the right-click menu.
- An update signed with the same certificate keeps its data and its microphone permission. So every release of Calm needs the same certificate, kept as a secret on GitHub.
- Not checked yet: Bramble on macOS 27, because GitHub had no free Macs with it. It has to pass before the extensions are built. The rest of the browser doesn't depend on it.
- For "nothing until you click", Bramble's closest setting is "When you click a login field: Open on focus". It also opens when a page moves the cursor by itself, so it needs a small change. Its launch-and-fill has to be switched off too.
- Learned from the proof test on 28 December 2026, all needed in Calm:
  - Start the extension's background before opening any of its pages, or Bramble's screen stays empty.
  - Keep the background awake. macOS 26 stops it about 30 seconds after its last event, even while a passkey card waits.
  - An unlocked Bramble hands over a passkey after one click unless the site insists on more, so Touch ID needs a change in Bramble (`Probe/patches/bramble-touch-id.patch`). Offer it to Bramble's makers. Until they take it, Calm has to include its own build.
  - Touch ID takes the focus from the page, and Bramble drops a fill when that happens. The same patch makes it wait.
  - The extension's session storage, where Bramble keeps its unlock key, is never written to disk and is empty after a restart.
  - `runtime.sendNativeMessage` reaches the app through the extension controller's delegate, with no extra helper app.
- Fix the bundle ID before the first download, because changing it later loses saved data. It's `io.github.bakedtoken.browser`. **(my call: it doesn't contain the name, so that can still change)**
- Safari's fraud warning is `isFraudulentWebsiteWarningEnabled`, on by default.
- This was designed on Linux, so nothing can be compiled there. The GitHub Mac build has to be the first thing working.

Left to the builder: code structure, file formats, exact wording, which public lists to bundle, animation, icon drafts, and test tools.
