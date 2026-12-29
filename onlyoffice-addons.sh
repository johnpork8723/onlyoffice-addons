#!/bin/bash
# ONLYOFFICE Desktop Editors (Flatpak) add-ons, all in one installer:
#   toolbar     floating mini toolbar on text selection (Document editor)
#   autoscroll  middle-click autoscroll (Document editor)
#   find        labelled "Find" and "Replace" buttons on the Home tab (Document editor)
#   border      Excel's extra border presets (thick outside, double bottom, top and double bottom...) in the Spreadsheet editor
#   ribbon      switch ribbon tabs with the mouse wheel (all editors)
#   font        Google Sans Flex interface font (all editors and the Home screen)
# Unofficial; not made or endorsed by ONLYOFFICE. License: AGPL-3.0 (see LICENSE).
#   Install all:        sudo bash onlyoffice-addons.sh
#   Remove all:         sudo bash onlyoffice-addons.sh remove
#   Leave some out:     sudo SKIP="font autoscroll" bash onlyoffice-addons.sh
# Run it again after every ONLYOFFICE update.
set -euo pipefail
APP=org.onlyoffice.desktopeditors
SKIP="${SKIP:-}"

ROOT="${ONLYOFFICE_DIR:-$(flatpak info --show-location "$APP")}"
mapfile -t DOC_PAGES < <(find "$ROOT" -type f -path '*/web-apps/apps/documenteditor/main/index.html')
mapfile -t SHEET_PAGES < <(find "$ROOT" -type f -path '*/web-apps/apps/spreadsheeteditor/main/index.html')
mapfile -t ALL_PAGES < <(find "$ROOT" -type f -path '*/web-apps/apps/*editor/main/index.html')
mapfile -t HOME_PAGES < <(find "$ROOT" -type f -path '*/desktopeditors/index.html' -not -path '*/editors/*')
[ "${#ALL_PAGES[@]}" -gt 0 ] || { echo "Could not find the editors inside $ROOT. Nothing was changed."; exit 1; }

# name | JS file | where (doc = Document editor, sheet = Spreadsheet editor, all = every editor, home = also the Home screen)
ADDONS=("toolbar|mini-toolbar.js|doc" "autoscroll|autoscroll.js|doc" "find|find-replace.js|doc" "border|border-menu.js|sheet" "ribbon|ribbon-wheel.js|all" "font|ui-font.js|home")

# Write a new file and swap it in, so Flatpak's stored original is never edited in place.
replace_with() { cp -p "$1" "$1.new"; cat > "$1.new"; mv -f "$1.new" "$1"; }
tag_re() { printf '<script src="%s"></script>' "${1//./\\.}"; }
strip() { local re; re=$(tag_re "$2"); grep -q "$re" "$1" && sed "s#$re##g" "$1" | replace_with "$1" || true; }

# Folders that belong to an add-on's scope. Prints one index.html path per line.
pages_for() {
  case "$1" in
    doc)  printf '%s\n' "${DOC_PAGES[@]}" ;;
    sheet) printf '%s\n' "${SHEET_PAGES[@]}" ;;
    all)  printf '%s\n' "${ALL_PAGES[@]}" ;;
    home) printf '%s\n' "${ALL_PAGES[@]}" "${HOME_PAGES[@]}" ;;
  esac
}
html_files() { local d; d=$(dirname "$1"); for f in "$d/index.html" "$d/index_loader.html"; do [ -f "$f" ] && echo "$f"; done; return 0; }

remove_addon() {  # name js where
  local page dir f
  while IFS= read -r page; do
    [ -n "$page" ] || continue
    dir=$(dirname "$page")
    while IFS= read -r f; do strip "$f" "$2"; rm -f "$f.orig"; done < <(html_files "$page")
    rm -f "$dir/$2"
  done < <(pages_for "$3")
}

js_toolbar() { cat <<'JS_TOOLBAR'
(function () {
  'use strict';
  var bar, api, state = {}, hooked = false;
  function getApi() { return (window.Asc && window.Asc.editor) || window.editor; }
  function rgb(hex) { return window.Common.Utils.ThemeColor.getRgbColor(hex); }

  function done() {
    if (api.asc_enableKeyEvents) api.asc_enableKeyEvents(true);
    if (window.Common && Common.NotificationCenter) Common.NotificationCenter.trigger('edit:complete');
  }
  function run(fn) {
    try { fn(); done(); } catch (e) { console.error('mini-toolbar', e); }
  }
  function hide() { closeMenu(); if (bar) bar.style.display = 'none'; }

  var fontSel, sizeSel, menu, painting = false;
  var last = { highlight: 'ffff00', color: 'ff0000' };
  var fonts = ['Aptos', 'Arial', 'Calibri', 'Cambria', 'Courier New', 'Georgia', 'Liberation Sans', 'Times New Roman', 'Verdana'];
  var SIZES = [8, 9, 10, 11, 12, 14, 16, 18, 20, 22, 24, 26, 28, 36, 48, 72];

  function el(tag, css, parent) {
    var e = document.createElement(tag);
    e.style.cssText = css || '';
    if (parent) parent.appendChild(e);
    return e;
  }
  function svg(body, w) {
    return '<svg width="' + (w || 20) + '" height="20" viewBox="0 0 ' + (w || 20) + ' 20" fill="none" stroke="currentColor" stroke-width="1.3">' + body + '</svg>';
  }
  function button(parent, html, title, css, onClick) {
    var b = el('button', 'border:0;color:var(--text-normal,#222);min-width:28px;height:28px;padding:0 3px;cursor:pointer;border-radius:4px;display:flex;flex-direction:column;align-items:center;justify-content:center;font:15px sans-serif;' + css, parent);
    b.innerHTML = html; b.title = title;
    b.addEventListener('mousedown', function (e) { e.preventDefault(); });
    b.addEventListener('click', function () { onClick(b); });
    return b;
  }
  function closeMenu() { if (menu) { menu.remove(); menu = null; } }
  function arrow(parent, title, items) {
    button(parent, svg('<path d="M2 8l3 3 3-3"/>', 10), title, 'min-width:12px;padding:0;margin-right:3px;', function (b) {
      var again = menu && menu.owner === b;
      closeMenu();
      if (again) return;
      menu = el('div', 'position:absolute;top:100%;margin-top:3px;background:var(--background-toolbar,#fff);color:var(--text-normal,#222);border:1px solid var(--border-toolbar,#bbb);border-radius:6px;box-shadow:0 3px 12px rgba(0,0,0,.25);padding:4px;display:grid;grid-template-columns:repeat(4,34px);gap:3px', bar);
      menu.owner = b;
      menu.style.left = Math.max(0, Math.min(b.offsetLeft - 60, bar.offsetWidth - 160)) + 'px';
      items.forEach(function (it) {
        button(menu, it[0], it[1], it[2], function () { closeMenu(); run(it[3]); });
      });
    });
  }

  function select(parent, title, width, onPick) {
    var s = el('select', 'height:30px;color:var(--text-normal,#222);background:var(--background-normal,#fff);border:1px solid var(--border-regular-control,#bbb);border-radius:5px;margin-right:3px;width:' + width + 'px', parent);
    s.title = title;
    s.addEventListener('change', function () { var v = s.value; run(function () { onPick(v); }); });
    return s;
  }
  // Build the option list only when it changes; otherwise just move the selection.
  function fill(s, values, current) {
    if (!s) return;
    if (s.source !== values) {
      s.textContent = ''; s.source = values; s.extra = null;
      var frag = document.createDocumentFragment();
      values.forEach(function (v) { el('option', '', frag).textContent = v; });
      s.appendChild(frag);
    }
    var v = String(current);
    if (s.value === v) return;
    if (s.extra) { s.extra.remove(); s.extra = null; }
    s.value = v;
    if (s.value !== v) {
      s.extra = el('option'); s.extra.textContent = v;
      s.insertBefore(s.extra, s.firstChild); s.value = v;
    }
  }
  function row() { return el('div', 'display:flex;gap:2px;align-items:center', bar); }
  function toggle(parent, key, html, title, css, method) {
    var b = button(parent, html, title, css, function () {
      run(function () { var on = !state[key]; api[method](on); state[key] = on; paint(); });
    });
    b.setAttribute('data-key', key);
  }
  function paint() {
    if (!bar || bar.style.display === 'none') return;
    bar.querySelectorAll('[data-key]').forEach(function (b) {
      b.style.background = state[b.getAttribute('data-key')] ? 'var(--highlight-button-pressed,#cde0ff)' : '';
    });
    fill(fontSel, fonts, state.font || '');
    fill(sizeSel, SIZES, state.size || '');
  }
  function stripe(c) { return '<span style="display:block;width:20px;height:4px;background:#' + c + '"></span>'; }
  function swatch(c) { return '<span style="display:block;width:20px;height:20px;border:1px solid #999;background:#' + c + '"></span>'; }
  function lines(marks) { return svg(marks + '<path d="M8 4h11M8 10h11M8 16h11"/>'); }
  function dots() { return '<g fill="#4c9be8" stroke="none"><rect x="1" y="2.5" width="3" height="3"/><rect x="1" y="8.5" width="3" height="3"/><rect x="1" y="14.5" width="3" height="3"/></g>'; }
  function nums() { return '<g fill="#4c9be8" stroke="none" font-size="6" font-family="sans-serif" font-weight="bold"><text x="1" y="6">1</text><text x="1" y="12">2</text><text x="1" y="18">3</text></g>'; }

  function highlight(c) {
    if (!c) api.SetMarkerFormat(true, false);
    else api.SetMarkerFormat(true, true, parseInt(c.slice(0, 2), 16), parseInt(c.slice(2, 4), 16), parseInt(c.slice(4), 16));
    api.SetMarkerFormat(false);
  }
  function split(parent, key, icon, title, apply, colors, extra) {
    var main = button(parent, icon + stripe(last[key]), title, '', function () { run(function () { apply(last[key]); }); });
    var items = colors.map(function (c) {
      return [swatch(c), '#' + c, '', function () { last[key] = c; main.lastChild.style.background = '#' + c; apply(c); }];
    });
    arrow(parent, title + ' options', items.concat(extra || []));
  }
  function listStyle(label, info) {
    return [label, 'List style', 'font-size:13px;', function () { api.put_ListTypeCustom(info); }];
  }
  function bulletStyle(ch, text, font) {
    return listStyle(ch, { Type: 'bullet', Lvl: [{ lvlJc: 'left', suff: 'tab', numFmt: { val: 'bullet' }, lvlText: text,
      rPr: { rFonts: { ascii: font, cs: font, eastAsia: font, hAnsi: font } } }] });
  }
  function numberStyle(label, fmt, text) {
    return listStyle(label, { Type: 'number', Lvl: [{ lvlJc: 'left', suff: 'tab', numFmt: { val: fmt }, lvlText: text }] });
  }
  var REMOVE = ['None', 'Remove list', 'font-size:10px;', function () { api.put_ListTypeCustom({ Type: 'remove' }); }];

  function build() {
    bar = el('div', 'position:fixed;display:none;z-index:900;background:var(--background-toolbar,#fff);color:var(--text-normal,#222);border:1px solid var(--border-toolbar,#bbb);border-radius:8px;box-shadow:0 3px 12px rgba(0,0,0,.25);padding:6px;zoom:0.8;flex-direction:column;gap:5px;font:13px sans-serif', document.body);
    bar.id = 'mini-toolbar';
    el('style', '', document.head).textContent = '#mini-toolbar button{background:transparent}#mini-toolbar button:hover{background:var(--highlight-button-hover,#e0e0e0)}';
    ['pointerdown', 'pointerup', 'mousedown', 'mouseup', 'click', 'wheel'].forEach(function (n) {
      bar.addEventListener(n, function (e) { e.stopPropagation(); });
    });
    var top = row();
    fontSel = select(top, 'Font', 170, function (v) { api.put_TextPrFontName(v); state.font = v; });
    sizeSel = select(top, 'Font size', 64, function (v) { api.put_TextPrFontSize(Number(v)); state.size = v; });
    button(top, 'A<sup style="color:#4c9be8">▲</sup>', 'Increase font size', 'display:block;font-size:17px;', function () { run(function () { api.FontSizeIn(); }); });
    button(top, 'A<sup style="color:#4c9be8">▼</sup>', 'Decrease font size', 'display:block;', function () { run(function () { api.FontSizeOut(); }); });
    button(top, svg('<path d="M3 11l6 6 4-5-5-5z" fill="#e8a15a"/><path d="M10 9l5-6 3 2-5 6"/>'), 'Format painter', '', function () {
      run(function () { painting = !painting; api.SetPaintFormat(painting ? 1 : 0); });
    }).setAttribute('data-key', 'painter');

    var bottom = row();
    toggle(bottom, 'bold', 'B', 'Bold', 'font-weight:bold;font-size:17px;', 'put_TextPrBold');
    toggle(bottom, 'italic', 'I', 'Italic', 'font-style:italic;font-family:serif;font-size:18px;', 'put_TextPrItalic');
    toggle(bottom, 'underline', '<u>U</u>', 'Underline', 'font-size:17px;', 'put_TextPrUnderline');
    split(bottom, 'highlight', '<span style="height:18px">' + svg('<path d="M3 17l2-5 9-9 3 3-9 9z"/>') + '</span>', 'Highlight', highlight,
      ['ffff00', '00ff00', '00ffff', 'ff00ff', '0000ff', 'ff0000', 'c0c0c0'],
      [['None', 'No highlight', 'font-size:10px;', function () { highlight(null); }]]);
    split(bottom, 'color', '<span style="line-height:17px">A</span>', 'Font color', function (c) { api.put_TextColor(rgb(c)); },
      ['000000', '7f7f7f', 'ff0000', 'ffc000', 'ffff00', '00b050', '0070c0', '7030a0']);
    button(bottom, lines(dots()), 'Bullets', '', function () { run(function () { api.put_ListTypeCustom({ Type: 'bullet' }); }); });
    arrow(bottom, 'Bullet options', [bulletStyle('•', '·', 'Symbol'), bulletStyle('o', 'o', 'Courier New'),
      bulletStyle('▪', '§', 'Wingdings'), bulletStyle('➢', 'Ø', 'Wingdings'), bulletStyle('✓', 'ü', 'Wingdings'), bulletStyle('–', '–', 'Arial'), REMOVE]);
    button(bottom, lines(nums()), 'Numbering', '', function () { run(function () { api.put_ListTypeCustom({ Type: 'number' }); }); });
    arrow(bottom, 'Numbering options', [numberStyle('1.', 'decimal', '%1.'), numberStyle('1)', 'decimal', '%1)'),
      numberStyle('A.', 'upperLetter', '%1.'), numberStyle('a)', 'lowerLetter', '%1)'), numberStyle('I.', 'upperRoman', '%1.'), numberStyle('i.', 'lowerRoman', '%1.'), REMOVE]);
  }

  function hook() {
    api = getApi();
    if (!api || hooked || !api.asc_registerCallback) return;
    hooked = true;
    [['asc_onBold', 'bold'], ['asc_onItalic', 'italic'], ['asc_onUnderline', 'underline']].forEach(function (p) {
      api.asc_registerCallback(p[0], function (v) { state[p[1]] = !!v; paint(); });
    });
    api.asc_registerCallback('asc_onFontFamily', function (f) {
      state.font = f.asc_getFontName ? f.asc_getFontName() : f.get_Name(); paint();
    });
    api.asc_registerCallback('asc_onFontSize', function (v) { state.size = v || ''; paint(); });
    api.asc_registerCallback('asc_onPaintFormatChanged', function (v) { painting = state.painter = !!v; paint(); });
    api.asc_registerCallback('asc_onInitEditorFonts', function (list) {
      var names = list.map(function (f) { return f.asc_getFontName(); }).sort();
      if (!names.length) return;
      fonts = names;
      // Prepare the toolbar and its font list now, so the first opening is instant.
      setTimeout(function () { if (!bar) build(); fill(fontSel, fonts, state.font || ''); paint(); }, 1000);
    });
  }

  var timer, down = null, lastClick = { t: 0, x: 0, y: 0 };
  function cancel() { clearTimeout(timer); hide(); }
  function dialogOpen() {
    return Array.prototype.some.call(document.querySelectorAll('.asc-window.modal'), function (w) { return w.offsetWidth > 0; });
  }
  function show(x, y) {
    if (!api || !api.asc_GetSelectedText || dialogOpen() || !api.asc_GetSelectedText()) return hide();
    if (!bar) build();
    bar.style.display = 'flex'; paint();
    var view = document.getElementById('id_main_view').getBoundingClientRect();
    var box = bar.getBoundingClientRect(), w = box.width, h = box.height;
    var left = Math.max(view.left + 4, Math.min(x - w / 3, view.right - w - 4));
    var topPos = y - h - 18;
    if (topPos < view.top + 4) topPos = y + 22;
    bar.style.left = left / 0.8 + 'px'; bar.style.top = topPos / 0.8 + 'px';
  }

  var wait = setInterval(function () { hook(); if (hooked) clearInterval(wait); }, 500);

  window.addEventListener('pointerdown', function (e) {
    if (bar && bar.contains(e.target)) return;
    cancel(); hook();
    // Only the page itself counts: not scrollbars, rulers, menus or panels.
    var onPage = e.button === 0 && e.target.closest && e.target.closest('#id_main_view');
    down = onPage ? { x: e.clientX, y: e.clientY } : null;
  }, true);
  window.addEventListener('pointerup', function (e) {
    if (!down || e.button !== 0) return;
    var x = e.clientX, y = e.clientY, now = Date.now();
    var dragged = Math.abs(x - down.x) + Math.abs(y - down.y) > 4;
    var again = now - lastClick.t < 500 && Math.abs(x - lastClick.x) + Math.abs(y - lastClick.y) < 6;
    lastClick = { t: now, x: x, y: y };
    down = null;
    if (!dragged && !again && !e.shiftKey) return;
    clearTimeout(timer);
    // Open as soon as the editor has handled the click; check once more if it was not ready.
    timer = setTimeout(function () {
      hook(); show(x, y);
      if (!bar || bar.style.display === 'none') timer = setTimeout(function () { show(x, y); }, 120);
    }, 10);
  }, true);
  window.addEventListener('keydown', function (e) {
    if (e.key === 'Escape' || !(bar && bar.contains(e.target))) cancel();
  }, true);
  window.addEventListener('wheel', function (e) { if (!(bar && bar.contains(e.target))) cancel(); }, { capture: true, passive: true });
  window.addEventListener('contextmenu', cancel, true);
  window.addEventListener('resize', cancel);
  window.addEventListener('blur', function () { if (!(bar && bar.contains(document.activeElement))) cancel(); });
})();
JS_TOOLBAR
}

js_autoscroll() { cat <<'JS_AUTOSCROLL'
(function () {
  'use strict';
  // Middle-click on the page to start autoscroll; move the mouse away from the anchor to scroll.
  // Click, Esc, a key press or the wheel stops it. Hold the button and drag for temporary autoscroll.
  // Scrolling is done by sending the editor the same wheel events a mouse wheel would.
  var DEAD = 12, GAIN = 10, MAX = 4000, EAT = 400;
  var active = false, held = false, moved = false, pressing = false, eatUntil = 0;
  var ax = 0, ay = 0, mx = 0, my = 0, accX = 0, accY = 0, last = 0, raf = 0;
  var icon = null, note = null, verified = false, misses = 0;

  function target() { return document.getElementById('id_main'); }
  function inPage(t) {
    return !!(t && t.closest && t.closest('#id_main_view') &&
      !t.closest('#id_vertical_scroll, #id_horizontal_scroll, #id_panel_right, #id_panel_bottom'));
  }
  function swallow(e) { e.preventDefault(); e.stopImmediatePropagation(); }
  function speed(d) { var a = Math.abs(d) - DEAD; return a <= 0 ? 0 : (d < 0 ? -1 : 1) * Math.min(MAX, a * GAIN); }
  function whole(v) { return v < 0 ? Math.ceil(v) : Math.floor(v); }

  function toast(x, y, text) {
    if (!note) {
      note = document.createElement('div');
      note.style.cssText = 'position:fixed;z-index:1000;padding:4px 8px;border-radius:4px;font:12px sans-serif;pointer-events:none;' +
        'border:1px solid var(--border-toolbar,#999);background:var(--background-toolbar,#fff);color:var(--text-normal,#333)';
      document.body.appendChild(note);
    }
    note.textContent = text;
    note.style.left = x + 'px';
    note.style.top = y + 'px';
    note.style.display = 'block';
    clearTimeout(note.timer);
    note.timer = setTimeout(function () { note.style.display = 'none'; }, 3000);
  }

  function showIcon() {
    if (!icon) {
      var st = document.createElement('style');
      st.textContent = 'html.oo-autoscroll,html.oo-autoscroll *{cursor:all-scroll !important}';
      document.head.appendChild(st);
      icon = document.createElement('div');
      icon.id = 'autoscroll-anchor';
      icon.style.cssText = 'position:fixed;z-index:1000;width:28px;height:28px;margin:-14px 0 0 -14px;border-radius:50%;' +
        'pointer-events:none;box-sizing:border-box;border:1px solid var(--border-toolbar,#999);' +
        'background:var(--background-toolbar,#fff);color:var(--text-normal,#333);opacity:.92;box-shadow:0 1px 4px rgba(0,0,0,.3)';
      icon.innerHTML = '<svg width="26" height="26" viewBox="0 0 28 28" fill="currentColor"><circle cx="14" cy="14" r="2.5"/>' +
        '<path d="M14 4l-4 5h8zM14 24l-4-5h8z"/></svg>';
      document.body.appendChild(icon);
    }
    icon.style.left = ax + 'px';
    icon.style.top = ay + 'px';
    icon.style.display = 'block';
  }

  // Send the editor a wheel event worth dx / dy pixels. Returns true if the editor handled it.
  function scrollBy(dx, dy) {
    var el = target();
    if (!el) return false;
    // The editor reads the old-style wheelDelta values: 120 units = 45 pixels, negative = down.
    var wx = dx ? -(dx + (dx > 0 ? 0.01 : -0.01)) * 120 / 45 : 0;
    var wy = dy ? -(dy + (dy > 0 ? 0.01 : -0.01)) * 120 / 45 : 0;
    var ev = new WheelEvent('mousewheel', { bubbles: true, cancelable: true, deltaMode: 0, deltaX: dx, deltaY: dy });
    Object.defineProperty(ev, 'wheelDelta', { value: dy ? wy : wx });
    Object.defineProperty(ev, 'wheelDeltaX', { value: wx });
    Object.defineProperty(ev, 'wheelDeltaY', { value: wy });
    return !el.dispatchEvent(ev);
  }
  function send(dx, dy) {
    if (scrollBy(dx, dy)) { verified = true; misses = 0; }
    else if (!verified && ++misses >= 10) {
      exit();
      toast(ax, ay, 'Autoscroll: the editor did not respond to scrolling');
    }
  }
  function frame(now) {
    if (!active) return;
    raf = requestAnimationFrame(frame);
    var dt = Math.min(now - last, 50) / 1000;
    last = now;
    accY += speed(my - ay) * dt;
    accX += speed(mx - ax) * dt;
    var dy = whole(accY), dx = whole(accX);
    accY -= dy;
    accX -= dx;
    if (dy) send(0, dy);
    if (active && dx) send(dx, 0);
  }
  function start(e) {
    ax = mx = e.clientX; ay = my = e.clientY;
    accX = accY = 0; moved = false; held = true; verified = false; misses = 0;
    showIcon();
    document.documentElement.classList.add('oo-autoscroll');
    active = true;
    last = performance.now();
    raf = requestAnimationFrame(frame);
  }
  function exit() {
    active = held = false;
    cancelAnimationFrame(raf);
    if (icon) icon.style.display = 'none';
    document.documentElement.classList.remove('oo-autoscroll');
  }

  function onDown(e) {
    if (e.type === 'mousedown' && pressing) return swallow(e);  // same press, already handled
    if (active) { exit(); pressing = true; swallow(e); return; }
    if (e.button === 1 && inPage(e.target)) {
      if (target()) { start(e); pressing = true; swallow(e); return; }
      toast(e.clientX, e.clientY, 'Autoscroll could not find the editor');
    }
    pressing = false;
    if (e.type === 'pointerdown') eatUntil = 0;
  }
  function onUp(e) {
    if (!pressing) return;
    swallow(e);
    pressing = false;
    eatUntil = Date.now() + EAT;
    if (held && e.button === 1) { held = false; if (moved) exit(); }
  }
  // Pointer events and plain mouse events are both handled, in case one kind does not arrive.
  ['pointerdown', 'mousedown'].forEach(function (t) { window.addEventListener(t, onDown, true); });
  ['pointerup', 'mouseup'].forEach(function (t) { window.addEventListener(t, onUp, true); });
  window.addEventListener('pointercancel', function () { pressing = held = false; }, true);
  // The rest of that press (mouse events, click, context menu) must not reach the editor either.
  ['mouseup', 'click', 'auxclick', 'dblclick', 'contextmenu'].forEach(function (t) {
    window.addEventListener(t, function (e) { if (pressing || Date.now() < eatUntil) swallow(e); }, true);
  });
  window.addEventListener('pointermove', function (e) {
    mx = e.clientX; my = e.clientY;
    if (held && Math.hypot(mx - ax, my - ay) > DEAD) moved = true;
  }, { capture: true, passive: true });
  window.addEventListener('keydown', function (e) {
    if (!active) return;
    if (e.key === 'Escape') swallow(e);
    exit();
  }, true);
  window.addEventListener('wheel', function () { if (active) exit(); }, { capture: true, passive: true });
  window.addEventListener('blur', function () { setTimeout(function () { if (!document.hasFocus()) exit(); }, 100); });
  document.addEventListener('visibilitychange', exit);
})();
JS_AUTOSCROLL
}

js_find() { cat <<'JS_FIND'
(function () {
  'use strict';
  // Adds labelled "Find" and "Replace" buttons to the Home tab (Document editor),
  // in place of the small Replace / Select-all icons. Change the words below if you like.
  var FIND_LABEL = 'Find', REPLACE_LABEL = 'Replace';
  var ID = 'oo-find-replace';
  var SVG = '<svg viewBox="0 0 16 16" width="16" height="16" fill="none" stroke="currentColor" stroke-width="1.3" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">';
  var ICON_FIND = SVG + '<circle cx="6.5" cy="6.5" r="4.2"/><path d="M9.8 9.8L14 14"/></svg>';
  var ICON_REPL = SVG + '<path d="M2 5h10M9.5 2.5L12 5 9.5 7.5"/><path d="M14 11H4M6.5 8.5L4 11l2.5 2.5"/></svg>';

  var st = document.createElement('style');
  st.textContent =
    '#' + ID + ' .oo-fr{display:flex;align-items:center;gap:6px;box-sizing:border-box;height:100%;min-width:96px;padding:0 8px;' +
    'border:1px solid transparent;border-radius:var(--border-radius-small,2px);background:transparent;color:var(--text-normal);' +
    'font-family:inherit;font-size:var(--font-size-base-app-custom,var(--font-size-base,11px));line-height:1;white-space:nowrap;cursor:pointer;text-align:left}' +
    '#' + ID + ' .oo-fr svg{flex:none;color:var(--icon-normal,var(--text-normal))}' +
    '#' + ID + ' .oo-fr:hover{background:var(--highlight-button-hover)}' +
    '#' + ID + ' .oo-fr:active{background:var(--highlight-button-pressed)}' +
    '#' + ID + ' .oo-fr:focus-visible{outline:1px solid var(--border-regular-control)}';
  (document.head || document.documentElement).appendChild(st);

  function run(act) {
    // Same thing Ctrl+F / Ctrl+H does.
    try {
      var c = window.DE && window.DE.getController('LeftMenu');
      if (c && c.onShortcut) { c.onShortcut(act); return; }
    } catch (e) {}
    if (act === 'replace') {
      var b = document.getElementById('id-toolbar-btn-replace');
      if (b) { b.click(); return; }
    }
    var code = act === 'replace' ? 72 : 70;
    var ev = new KeyboardEvent('keydown', { key: act === 'replace' ? 'h' : 'f', ctrlKey: true, bubbles: true, cancelable: true });
    Object.defineProperty(ev, 'keyCode', { get: function () { return code; } });
    Object.defineProperty(ev, 'which', { get: function () { return code; } });
    (document.activeElement || document).dispatchEvent(ev);
  }

  function build() {
    var slot = document.getElementById('slot-btn-replace');
    var old = slot && slot.closest('.group');
    if (!old || !old.parentNode) return;
    var g = document.createElement('div');
    g.id = ID; g.className = 'group small';
    g.innerHTML =
      '<div class="elset"><button type="button" class="oo-fr" data-act="search">' + ICON_FIND + '<span>' + FIND_LABEL + '</span></button></div>' +
      '<div class="elset"><button type="button" class="oo-fr" data-act="replace">' + ICON_REPL + '<span>' + REPLACE_LABEL + '</span></button></div>';
    // Keep the text selection and editor focus when pressing the buttons.
    g.addEventListener('mousedown', function (e) { e.preventDefault(); });
    g.addEventListener('click', function (e) {
      var b = e.target.closest && e.target.closest('.oo-fr');
      if (b) run(b.getAttribute('data-act'));
    });
    old.parentNode.insertBefore(g, old);
    old.style.display = 'none';
  }

  (function wait() {
    var have = document.getElementById(ID);
    if (!have) build();
    setTimeout(wait, document.getElementById(ID) ? 3000 : 400);
  })();
})();
JS_FIND
}

js_border() { cat <<'JS_BORDER'
(function () {
  'use strict';
  // Adds Excel's extra border presets to the Spreadsheet editor's border menu, in Excel's order:
  //   after "Outside borders":  Thick outside borders
  //   after "Inside borders":   Bottom double / Thick bottom / Top and bottom /
  //                             Top and thick bottom / Top and double bottom
  // Nothing that is already in the menu is changed or removed. Lines use the border colour
  // chosen in the same menu; "thin" parts are always thin, like in Excel.
  var DONE = false;

  var G = '<g opacity=".5" stroke-dasharray="1 1.5" stroke-width="1"><rect x="3.5" y="3.5" width="13" height="11"/><path d="M10 3.5v11M3.5 9h13"/></g>';
  function line(y, w) { return '<path d="M3 ' + y + 'h14" stroke-width="' + w + '"/>'; }
  function svg(inner) {
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 20"><g fill="none" stroke="#000">' + G + inner + '</g></svg>';
  }
  var ICON = {
    thickOuter:     svg('<rect x="3.5" y="3.5" width="13" height="11" stroke-width="2.2"/>'),
    bottomDouble:   svg(line(14.5, 1.1) + line(16.5, 1.1)),
    thickBottom:    svg(line(15, 2.4)),
    topBottom:      svg(line(3.5, 1.2) + line(14.5, 1.2)),
    topThickBottom: svg(line(3.5, 1.2) + line(15, 2.4)),
    topDoubleBottom:svg(line(3.5, 1.2) + line(14.5, 1.1) + line(16.5, 1.1))
  };
  // Which edges get which line style (T = thin, K = thick, D = double).
  var SPEC = {
    thickOuter:      { caption: 'Thick outside borders',      top: 'K', bottom: 'K', left: 'K', right: 'K' },
    bottomDouble:    { caption: 'Bottom double border',       bottom: 'D' },
    thickBottom:     { caption: 'Thick bottom border',        bottom: 'K' },
    topBottom:       { caption: 'Top and bottom border',      top: 'T', bottom: 'T' },
    topThickBottom:  { caption: 'Top and thick bottom border',top: 'T', bottom: 'K' },
    topDoubleBottom: { caption: 'Top and double bottom border',top: 'T', bottom: 'D' }
  };
  var PLAN = [
    { after: 'outer', items: ['thickOuter'] },
    { after: 'inner', items: ['--', 'bottomDouble', 'thickBottom', 'topBottom', 'topThickBottom', 'topDoubleBottom'] }
  ];
  var PREFIX = 'oo-bd:';

  // Icons are masks filled with the theme's own icon colour, so light and dark themes
  // (and switching between them) need no extra code.
  var css = '.menu-item-icon.oo-bd-ico{background:var(--icon-normal,var(--text-normal,#444)) !important;' +
    '-webkit-mask-repeat:no-repeat;mask-repeat:no-repeat;-webkit-mask-position:center;mask-position:center;-webkit-mask-size:20px 20px;mask-size:20px 20px}';
  Object.keys(ICON).forEach(function (k) {
    var u = 'url("data:image/svg+xml;utf8,' + encodeURIComponent(ICON[k]) + '")';
    css += '.menu-item-icon.oo-bd-' + k + '{-webkit-mask-image:' + u + ';mask-image:' + u + '}';
  });
  var st = document.createElement('style');
  st.textContent = css;
  (document.head || document.documentElement).appendChild(st);

  function apply(key, tb, api) {
    var S = Asc.c_oAscBorderStyles, O = Asc.c_oAscBorderOptions, sp = SPEC[key];
    var style = { T: S.Thin, K: S.Thick, D: S.Double };
    var c = tb.btnBorders && tb.btnBorders.options.borderscolor, b = [];
    ['top', 'bottom', 'left', 'right'].forEach(function (edge) {
      if (sp[edge]) b[O[edge.charAt(0).toUpperCase() + edge.slice(1)]] = new Asc.asc_CBorder(style[sp[edge]], c);
    });
    api.asc_setCellBorders(b);
    Common.NotificationCenter.trigger('edit:complete', tb);
  }

  function indexOfBorder(menu, id) {
    for (var i = 0; i < menu.items.length; i++) {
      var o = menu.items[i].options;
      if (o && o.borderId === id) return i;
    }
    return -1;
  }

  function attach() {
    try {
      var ctl = window.SSE && window.SSE.getController('Toolbar');
      var tb = ctl && ctl.toolbar, menu = tb && tb.btnBorders && tb.btnBorders.menu;
      if (menu && menu.items && menu.items.length && ctl.api && window.Asc && Asc.asc_CBorder &&
          Asc.c_oAscBorderStyles && Asc.c_oAscBorderStyles.Double !== undefined && Asc.c_oAscBorderStyles.Thick !== undefined) {
        if (DONE) return;
        DONE = true;
        PLAN.forEach(function (g) {
          var at = indexOfBorder(menu, g.after);
          if (at < 0) return;                               // anchor not found: leave the menu alone
          at++;
          g.items.forEach(function (k) {
            if (k === '--') menu.insertItem(at++, { caption: '--' });
            else menu.insertItem(at++, { caption: SPEC[k].caption, iconCls: 'oo-bd-ico oo-bd-' + k, value: PREFIX + k });
          });
        });
        menu.on('item:click', function (m, item) {
          var v = item && (item.value || (item.options && item.options.value));
          if (typeof v === 'string' && v.indexOf(PREFIX) === 0 && SPEC[v.slice(PREFIX.length)]) apply(v.slice(PREFIX.length), tb, ctl.api);
        });
        return;
      }
    } catch (e) {}
    setTimeout(attach, 500);
  }
  attach();
})();
JS_BORDER
}

js_ribbon() { cat <<'JS_RIBBON'
(function () {
  'use strict';
  // Scroll the mouse wheel over the ribbon's tab row to switch tabs, like in Word.
  var STEP = 20, PAUSE = 60, acc = 0, lastEvent = 0, lastStep = 0;

  window.addEventListener('wheel', function (e) {
    if (!e.target.closest || Math.abs(e.deltaX) > Math.abs(e.deltaY)) return;  // sideways: built-in scrolling
    var box = e.target.closest('.tabs');
    var row = box && box.querySelector(':scope > ul');
    if (!row || !row.querySelector(':scope > .ribtab')) return;
    e.preventDefault();
    e.stopPropagation();

    var now = Date.now();
    if (now - lastEvent > 300) acc = 0;
    lastEvent = now;
    if (now - lastStep < PAUSE) { acc = 0; return; }  // ignore touchpad inertia
    acc += e.deltaMode === 0 ? e.deltaY : e.deltaY * STEP;
    if (Math.abs(acc) < STEP) return;

    var tabs = Array.prototype.filter.call(row.children, function (li) {
      return li.classList.contains('ribtab') && !li.classList.contains('x-lone') && li.offsetParent !== null;
    });
    var next = tabs.indexOf(row.querySelector(':scope > .ribtab.active')) + (acc > 0 ? 1 : -1);
    acc = 0;
    if (next < 0 || next >= tabs.length || tabs.indexOf(row.querySelector(':scope > .ribtab.active')) < 0) return;
    lastStep = now;
    tabs[next].click();  // same as clicking the tab, so ONLYOFFICE does the switching
    tabs[next].scrollIntoView({ inline: 'nearest', block: 'nearest' });
  }, { capture: true, passive: false });
})();
JS_RIBBON
}

js_font() { cat <<'JS_FONT'
(function () {
  'use strict';
  // Change the font name below to use another installed font. Sizes are left as they are.
  var FONT = '"Google Sans Flex", "Google Sans", system-ui, "Noto Sans", sans-serif';
  var st = document.createElement('style');
  st.id = 'ui-font-addon';
  // !important is needed because the editor sets this variable itself on the page.
  st.textContent = ':root{--font-family-base-custom:' + FONT + ' !important}' +
                   'body{font-family:var(--font-family-base-custom)}';
  (document.head || document.documentElement).appendChild(st);
})();
JS_FONT
}

install_addon() {  # name js where
  local page dir f tag
  tag="<script src=\"$2\"></script>"
  while IFS= read -r page; do
    [ -n "$page" ] || continue
    dir=$(dirname "$page")
    "js_$1" > "$dir/$2"; chmod 644 "$dir/$2"
    while IFS= read -r f; do
      grep -q '</body>' "$f" || { echo "Unexpected file layout: $f was not changed."; continue; }
      strip "$f" "$2"
      sed "s|</body>|$tag</body>|" "$f" | replace_with "$f"
    done < <(html_files "$page")
  done < <(pages_for "$3")
}

# Clean up an add-on that was dropped (page memory), in case an earlier version of this script installed it.
remove_addon page page-memory.js doc

REMOVE=0; [ "${1:-}" = "remove" ] && REMOVE=1
for a in "${ADDONS[@]}"; do
  IFS='|' read -r name js where <<< "$a"
  if [ "$REMOVE" = 1 ] || [[ " $SKIP " == *" $name "* ]]; then
    remove_addon "$name" "$js" "$where"
  else
    install_addon "$name" "$js" "$where"
  fi
done

if [ "$REMOVE" = 1 ]; then echo "All add-ons removed. Restart ONLYOFFICE."; exit 0; fi

# Check that every add-on that should be installed is really in its pages.
for a in "${ADDONS[@]}"; do
  IFS='|' read -r name js where <<< "$a"
  [[ " $SKIP " == *" $name "* ]] && continue
  re=$(tag_re "$js")
  while IFS= read -r page; do
    [ -n "$page" ] || continue
    grep -q "$re" "$page" || { echo "Install failed for $name: $page was not changed."; exit 1; }
  done < <(pages_for "$where")
done
[ "${#HOME_PAGES[@]}" -gt 0 ] || echo "Note: the Home screen page was not found; the font was only changed in the editors."
echo "Installed in ${#ALL_PAGES[@]} editors. Close ONLYOFFICE completely, then open it again."
VER=$(flatpak info "$APP" 2>/dev/null | awk '/Version:/{print $2; exit}' || true)
[ -n "${VER:-}" ] && echo "ONLYOFFICE version detected: $VER (these add-ons were developed on 10.0.0). If a feature misbehaves, note the version and report it."
