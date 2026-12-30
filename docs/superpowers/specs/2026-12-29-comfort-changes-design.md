# Calm: changes after the first try

Date: 29 December 2026
Status: approved on 29 December 2026, as described in chat

## Why
The first hands-on try of Calm found right-click downloads doing nothing, a find bar that gives no
count or highlight, a full screen that feels like a separate screen, a sidebar that wants a quicker
key, slow loading and a very plain look. The goal is a browser that is still quiet, with some life.

## Changes, in order
1. **Downloads.** Right-click download items save the file. (Built first, on its own.)
2. **Find.** "3 of 17", every match highlighted, the current one more strongly. Return, ⇧Return,
   ⌘G and ⇧⌘G step through. Closing the bar removes the highlights.
3. **Full screen video.** The Calm window goes full screen and the video fills it. No separate
   screen and no "Press esc" banner. Esc leaves.
4. **Sidebar.** ⌘S hides and shows it (replacing ⌃⌘S). A setting, off by default, shows the hidden
   sidebar when the pointer reaches the left edge and hides it when the pointer leaves.
5. **Themes.** System (today's look), Sand, Ocean, Forest, Plum, Midnight. They colour the toolbar,
   sidebar, find bar and blank tab. Websites are not changed. Chosen in Settings, remembered.
6. **Speed.** Compare with a Safari private window on the user's Mac. Ad and tracker blocking, already
   in the main design, is its own later step with its own plan.

## Not goals
Changing how websites look, custom theme editing, keeping a cache between launches.

## Approaches
- **Find:** WebKit's own find (no count, one selection) against a page script using the CSS Custom
  Highlight API (counts and highlights without changing the page). The script, in its own content
  world, is chosen. It reaches text in the main frame only.
- **Full screen:** turn WebKit's element full screen off and fill the window ourselves, against
  keeping it. Filling the window ourselves is chosen.
