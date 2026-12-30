import WebKit

/// Finds, counts and highlights words on a page, without changing its text. It reads the page's own
/// frame; words only inside another frame are left to WebKit's find.
@MainActor
enum FindScript {
    static let world = WKContentWorld.world(name: "CalmFind")

    static let clear = """
        CSS.highlights.delete('calm-find'); CSS.highlights.delete('calm-find-current');
        globalThis.calmFind = null;
        """

    /// Takes `text` and `step` (1 or -1). Returns which match is current, and how many there are.
    static let find = #"""
        const lower = s => { const l = s.toLowerCase(); return l.length === s.length ? l : s; };
        const needle = lower(text).replace(/\s+/g, ' ');
        const chars = [], places = [];
        const walker = document.createTreeWalker(document.body || document.documentElement, NodeFilter.SHOW_TEXT);
        let block = null, space = true;
        for (let node; (node = walker.nextNode());) {
          const parent = node.parentElement;
          if (!parent || parent.closest('script, style, noscript, textarea')) continue;
          if (getComputedStyle(parent).display !== 'contents'
              && !parent.checkVisibility({ visibilityProperty: true })) continue;
          let holder = parent;
          while (holder.parentElement && /^(inline|contents)/.test(getComputedStyle(holder).display))
            holder = holder.parentElement;
          if (holder !== block) {
            if (block) { chars.push('\n'); places.push(null); }
            block = holder;
            space = true;
          }
          const value = lower(node.data);
          for (let i = 0; i < value.length; i++) {
            const blank = /\s/.test(value[i]);
            if (blank && space) continue;
            chars.push(blank ? ' ' : value[i]);
            places.push([node, i]);
            space = blank;
          }
        }
        const all = chars.join('');
        const ranges = [];
        for (let at = all.indexOf(needle); at >= 0 && ranges.length < 1000; at = all.indexOf(needle, at + needle.length)) {
          const range = new Range();
          range.setStart(...places[at]);
          const last = places[at + needle.length - 1];
          range.setEnd(last[0], last[1] + 1);
          ranges.push(range);
        }
        const before = globalThis.calmFind;
        CSS.highlights.delete('calm-find');
        CSS.highlights.delete('calm-find-current');
        globalThis.calmFind = null;
        if (!ranges.length) return [0, 0];
        const current = before && before.needle === needle
          ? (before.current + step + ranges.length) % ranges.length
          : Math.max(0, ranges.findIndex(range => range.getBoundingClientRect().bottom > 0));
        globalThis.calmFind = { needle, current };
        if (!document.getElementById('calm-find-style')) {
          const style = document.createElement('style');
          style.id = 'calm-find-style';
          style.textContent = '::highlight(calm-find) { background-color: #ffe36e; color: black; }'
            + '::highlight(calm-find-current) { background-color: #ff7a00; color: black; }';
          document.documentElement.append(style);
        }
        CSS.highlights.set('calm-find', new Highlight(...ranges));
        const one = new Highlight(ranges[current]);
        one.priority = 1;
        CSS.highlights.set('calm-find-current', one);
        ranges[current].startContainer.parentElement.scrollIntoView({ block: 'center', inline: 'nearest' });
        return [current + 1, ranges.length];
        """#
}
