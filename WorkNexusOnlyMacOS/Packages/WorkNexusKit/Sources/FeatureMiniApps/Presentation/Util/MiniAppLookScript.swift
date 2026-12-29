/// New (no Dart counterpart): the script behind `MiniAppLookCapability`. It judges the page by what is painted at a grid of
/// points, not by what the page says of itself, and turns the colours over with one filter on the root element: that is
/// the one element whose filter leaves the page's fixed bars where they are, and it covers the page's canvas too.
/// The filter stops short of a full inversion, so white becomes a dark grey, not black; pictures get the exact opposite.
/// A drawing (`canvas`, SVG) turns with the page: a chart's dark lines on nothing would vanish on a dark page.
enum MiniAppLookScript {
    static let source = """
    (function () {
      if (window.__wnLook || !/html/.test(document.contentType)) return;
      const call = (name, ...args) => {
        try { return Promise.resolve(window.webkit.messageHandlers.wnBridge.postMessage({ name, token: '__TOKEN__', args })); }
        catch (e) { return Promise.resolve(null); }
      };
      const wantsDark = matchMedia('(prefers-color-scheme: dark)');
      const ROOT = 'html{filter:invert(.93) hue-rotate(180deg)!important}';
      const PICTURES = 'img:not([src*=".svg"]):not([src^="data:image/svg"]),video,[style*="url("]' +
        '{filter:invert(1) contrast(1.163) hue-rotate(180deg)!important}' +
        '[style*="url("] img,[style*="url("] video{filter:none!important}';
      const sheets = new WeakMap();
      let matching = false, turned = false, told = null, pending = 0;

      function setSheet(doc, css) {
        const have = sheets.get(doc);
        try {
          const others = [].slice.call(doc.adoptedStyleSheets).filter((s) => s !== have);
          if (!css) { if (have && others.length !== doc.adoptedStyleSheets.length) doc.adoptedStyleSheets = others; return; }
          if (have && others.length !== doc.adoptedStyleSheets.length) return;
          let sheet = have;
          if (!sheet) {
            sheet = new doc.defaultView.CSSStyleSheet({ media: 'screen' });
            sheet.replaceSync(css);
            sheets.set(doc, sheet);
          }
          doc.adoptedStyleSheets = others.concat(sheet);
        } catch (e) {}
      }
      // The document of a frame of the same site; null for another site's, which a page may not look into.
      function inside(frame) { try { return frame.contentDocument; } catch (e) { return null; } }
      // A frame is painted into the page, so the page's filter turns it too: only its pictures need turning back.
      function dressFrames(doc, on) {
        for (const frame of doc.querySelectorAll('iframe,frame')) {
          const its = inside(frame);
          if (its && its.documentElement) { setSheet(its, on ? PICTURES : null); dressFrames(its, on); }
        }
      }
      function turn(on) {
        turned = on;
        setSheet(document, on ? ROOT + PICTURES : null);
        dressFrames(document, on);
      }

      const ink = document.createElement('canvas');
      ink.width = ink.height = 1;
      const brush = ink.getContext('2d', { willReadFrequently: true });
      const read = new Map();
      // [how light 0...1, how opaque 0...1] of a CSS colour in any notation.
      function shade(color) {
        let s = read.get(color);
        if (!s) {
          brush.clearRect(0, 0, 1, 1);
          brush.fillStyle = color;
          brush.fillRect(0, 0, 1, 1);
          const p = brush.getImageData(0, 0, 1, 1).data;
          s = [(0.2126 * p[0] + 0.7152 * p[1] + 0.0722 * p[2]) / 255, p[3] / 255];
          if (read.size > 500) read.clear();
          read.set(color, s);
        }
        return s;
      }
      // What is painted at a point: true dark, false light, null a picture or something not told.
      function darkAt(doc, x, y) {
        let el = doc.elementFromPoint(x, y);
        while (el && el.shadowRoot) {
          const deeper = el.shadowRoot.elementFromPoint(x, y);
          if (!deeper || deeper === el) break;
          el = deeper;
        }
        if (el && /^I?FRAME$/.test(el.tagName)) {
          const its = inside(el), box = el.getBoundingClientRect();
          return its && its.documentElement ? darkAt(its, x - box.left, y - box.top) : null;
        }
        if (el && /^(IMG|VIDEO|CANVAS|EMBED|OBJECT)$/.test(el.tagName)) return null;
        const view = doc.defaultView;
        for (; el; el = el.parentElement || (el.getRootNode() || {}).host) {
          const style = view.getComputedStyle(el), s = shade(style.backgroundColor);
          if (s[1] > 0.9) return s[0] < 0.4;
          if (/url\\(/.test(style.backgroundImage)) return null;
        }
        // The bare canvas: dark only for a page that says it can be drawn so, in its styles or in its head.
        let scheme = view.getComputedStyle(doc.documentElement).colorScheme || 'normal';
        if (scheme === 'normal') scheme = (doc.querySelector('meta[name="color-scheme"]') || {}).content || '';
        return /dark/.test(scheme) && (wantsDark.matches || !/light/.test(scheme));
      }
      // Whether the page shows the other look than the app's; null while there is nothing to go by.
      function needsTurning() {
        const w = innerWidth, h = innerHeight;
        if (!w || !h || !document.body) return null;
        if (document.readyState !== 'complete' && !document.body.innerText.trim()) return null;
        let dark = 0, light = 0;
        for (let i = 0; i < 5; i++) for (let j = 0; j < 5; j++) {
          const d = darkAt(document, (i + 0.5) * w / 5, (j + 0.5) * h / 5);
          if (d === true) dark++; else if (d === false) light++;
        }
        if (dark === light) return null;
        return (dark > light) !== wantsDark.matches;
      }
      function check() {
        pending = 0;
        if (!matching) return;
        const needs = needsTurning();
        if (needs === null) { if (turned) turn(true); return; }
        turn(needs);
        const result = wantsDark.matches + '|' + needs;
        if (result !== told) { told = result; call('wnLookResult', wantsDark.matches, needs); }
      }
      function soon(ms) { clearTimeout(pending); pending = setTimeout(check, ms); }
      // Pages draw themselves over a while: looked at a few times, then only when something about its look may have changed.
      function watchFor() { check(); [150, 400, 800, 1500, 3000, 5000].forEach((ms) => setTimeout(check, ms)); }

      window.__wnLook = (on) => { matching = on; if (on) watchFor(); else turn(false); };

      call('wnLookStart', wantsDark.matches).then((answer) => {
        if (!answer || !answer.match) return;
        matching = true;
        if (answer.turn === true) turn(true);
        if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', watchFor); else watchFor();
      });
      wantsDark.addEventListener('change', () => { if (matching) watchFor(); });
      addEventListener('load', (e) => {
        if (matching && (e.target === document || /^I?FRAME$/.test(e.target.tagName || ''))) check();
      }, true);
      document.addEventListener('visibilitychange', () => { if (!document.hidden) soon(100); });
      const restyled = new MutationObserver(() => soon(300));
      const watchStyle = () => [document.documentElement, document.body].forEach((el) => {
        if (el) restyled.observe(el, { attributes: true, attributeFilter: ['class', 'style', 'data-theme', 'data-color-mode', 'data-bs-theme'] });
      });
      if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', watchStyle); else watchStyle();
    })();
    """
}
