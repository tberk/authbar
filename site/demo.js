// AuthBar site: the themes, the copy button and the demo panel.
// The demo's accounts and codes are made up; nothing here is a real secret.
(function () {
  'use strict';

  var FLASH_MS = 1600;
  var RING_LENGTH = 62.83; // circumference of the r=10 countdown ring

  // Themes. This part runs before the page is drawn, so a saved theme never flashes in late.
  // Without a data-theme the page follows the visitor's light or dark setting, like System in the app.

  var THEMES = ['light', 'dark', 'oled', 'matrix', 'phosphor', 'synthwave'];
  var root = document.documentElement;
  var toolbarColors = document.querySelectorAll('meta[name="theme-color"]');
  var systemColors = Array.prototype.map.call(toolbarColors, function (meta) { return meta.content; });

  // Kept in this browser only, so the theme survives a reload and a change of language.
  function savedTheme() {
    try { return localStorage.getItem('theme'); } catch (e) { return null; }
  }

  function saveTheme(theme) {
    try {
      if (theme === 'system') localStorage.removeItem('theme'); else localStorage.setItem('theme', theme);
    } catch (e) { /* Storage is blocked: the theme lasts until the page closes. */ }
  }

  function applyTheme(theme) {
    if (THEMES.indexOf(theme) === -1) theme = 'system';
    if (theme === 'system') root.removeAttribute('data-theme'); else root.setAttribute('data-theme', theme);
    document.querySelectorAll('[data-set-theme]').forEach(function (button) {
      button.setAttribute('aria-pressed', String(button.getAttribute('data-set-theme') === theme));
    });
    var rain = document.querySelector('[data-rain]');
    if (theme === 'matrix' && rain && !rain.firstChild) makeItRain(rain);
    colorToolbar(theme);
  }

  // The browser's own toolbar takes the page's colour.
  function colorToolbar(theme) {
    if (!document.body) return; // the stylesheet may still be on its way
    var ground = getComputedStyle(root).getPropertyValue('--toolbar').trim();
    toolbarColors.forEach(function (meta, i) { meta.content = theme === 'system' ? systemColors[i] : ground; });
  }

  // Columns of katakana and digits for Matrix, always the same ones.
  function makeItRain(rain) {
    var glyphs = 'アカサタナハマヤラ0123456789ウキスツヌ';
    for (var i = 0; i < 34; i++) {
      var column = document.createElement('span');
      for (var j = 0; j < 30; j++) column.textContent += glyphs[(i * 7 + j * 11 + i * j) % glyphs.length];
      column.style.height = 90 + (i * 167) % 560 + 'px';
      rain.appendChild(column);
    }
  }

  applyTheme(savedTheme());
  document.addEventListener('DOMContentLoaded', function () {
    applyTheme(savedTheme());
    document.querySelectorAll('[data-set-theme]').forEach(function (button) {
      button.addEventListener('click', function () {
        var theme = button.getAttribute('data-set-theme');
        saveTheme(theme);
        applyTheme(theme);
      });
    });
    setUpCopyButton();
    setUpDemo();
  });
  // Going back to a page the browser kept in memory: the theme may have changed since.
  window.addEventListener('pageshow', function (event) {
    if (event.persisted) applyTheme(savedTheme());
  });

  // Copy button for the Homebrew command

  function setUpCopyButton() {
    var copyButton = document.querySelector('[data-copy-target]');
    var source = document.getElementById(copyButton.getAttribute('data-copy-target'));
    var label = copyButton.querySelector('[data-copy-label]');
    var idleLabel = label.textContent;
    var idleTitle = copyButton.title;
    var copyTimer;
    copyButton.addEventListener('click', function () {
      var done = function () {
        clearTimeout(copyTimer);
        copyButton.classList.add('is-copied');
        copyButton.title = copyButton.getAttribute('data-copied-title');
        label.textContent = copyButton.getAttribute('data-copied-label');
        copyTimer = setTimeout(function () {
          copyButton.classList.remove('is-copied');
          copyButton.title = idleTitle;
          label.textContent = idleLabel;
        }, FLASH_MS);
      };
      if (!navigator.clipboard || !navigator.clipboard.writeText) return;
      navigator.clipboard.writeText(source.textContent.trim()).then(done, function () {});
    });
  }

  // Demo panel

  // A stable fake 6-digit code per account and 30 second window.
  function codeFor(name, win) {
    var h = 5381, s = name + ':' + win;
    for (var i = 0; i < s.length; i++) h = ((h * 33) ^ s.charCodeAt(i)) >>> 0;
    // Mixed once more, or the next window's code would differ only in its last digit.
    h = Math.imul(h ^ (h >>> 15), 2654435761) >>> 0;
    h = (h ^ (h >>> 13)) >>> 0;
    var d = String(h % 1000000).padStart(6, '0');
    return d.slice(0, 3) + ' ' + d.slice(3);
  }

  function setUpDemo() {
    var demo = document.querySelector('[data-demo]');
    var panel = demo.querySelector('.panel');
    var toggle = document.querySelector('[data-demo-toggle]');
    var clock = document.querySelector('[data-clock]');
    var search = demo.querySelector('[data-demo-search]');
    var list = demo.querySelector('[data-demo-tiles]');
    var sections = demo.querySelectorAll('[data-demo-section]');
    var empty = demo.querySelector('[data-demo-empty]');
    var status = demo.querySelector('[data-demo-status]');
    var tiles = Array.prototype.slice.call(demo.querySelectorAll('.tile'));
    var faces = demo.querySelector('[data-demo-code]').content;

    var state = { active: tiles[0], copied: null, query: '' };
    var flashTimer;

    tiles.forEach(function (tile) {
      tile.appendChild(faces.cloneNode(true));
      tile.querySelector('.issuer').textContent = tile.getAttribute('data-name');
    });

    function matches(tile) {
      return tile.getAttribute('data-search').indexOf(state.query) !== -1;
    }

    function render() {
      var now = Date.now();
      var win = Math.floor(now / 30000);
      var left = 30 - (Math.floor(now / 1000) % 30);
      var dash = ((left / 30) * RING_LENGTH).toFixed(1) + ' ' + RING_LENGTH;
      var visible = tiles.filter(matches);
      var active = state.query ? visible[0] : state.active;

      tiles.forEach(function (tile) {
        var shown = visible.indexOf(tile) !== -1;
        tile.hidden = !shown;
        tile.classList.toggle('is-active', tile === active && tile !== state.copied);
        tile.classList.toggle('is-copied', tile === state.copied);
        tile.querySelector('[data-code]').textContent = codeFor(tile.getAttribute('data-name'), win);
        tile.querySelector('[data-secs]').textContent = left;
        tile.querySelector('[data-ring]').setAttribute('stroke-dasharray', dash);
      });
      list.classList.toggle('is-expiring', left <= 5);
      list.style.setProperty('--lit', Math.ceil(left / 5)); // Phosphor's six blocks, five seconds each

      // While searching, one heading counts the matches, as in the app.
      sections.forEach(function (heading, i) {
        if (!heading.restingText) heading.restingText = heading.textContent;
        heading.hidden = Boolean(state.query) && (i > 0 || visible.length === 0);
        heading.textContent = state.query
          ? demo.getAttribute(visible.length === 1 ? 'data-match' : 'data-matches').replace('{count}', visible.length)
          : heading.restingText;
      });
      empty.hidden = visible.length > 0;
    }

    function copy(tile) {
      clearTimeout(flashTimer);
      state.active = tile;
      state.copied = tile;
      status.textContent = demo.getAttribute('data-copied-status').replace('{name}', tile.getAttribute('data-name'));
      flashTimer = setTimeout(function () {
        state.copied = null;
        status.textContent = '';
        render();
      }, FLASH_MS);
      render();
    }

    tiles.forEach(function (tile) {
      var select = function () {
        if (state.query) return;
        state.active = tile;
        render();
      };
      tile.addEventListener('mouseenter', select);
      tile.addEventListener('focus', select);
      tile.addEventListener('click', function () { copy(tile); });
    });

    search.addEventListener('input', function () {
      var query = search.value.trim().toLowerCase();
      // Hold the panel's height while fewer tiles are showing.
      if (query && !state.query) list.style.minHeight = list.getBoundingClientRect().height + 'px';
      if (!query) list.style.minHeight = '';
      state.query = query;
      render();
    });
    search.addEventListener('keydown', function (event) {
      if (event.key !== 'Enter' || event.isComposing) return;
      var first = tiles.filter(matches)[0];
      if (first) copy(first);
    });

    // The menu bar: its icon opens and closes the panel, and the clock is the visitor's own.
    toggle.addEventListener('click', function () {
      var isOpen = panel.classList.toggle('is-closed') === false;
      toggle.setAttribute('aria-expanded', String(isOpen));
    });
    var day = new Intl.DateTimeFormat(root.lang, { weekday: 'short', day: 'numeric', month: 'short' });
    var time = new Intl.DateTimeFormat(root.lang, { hour: 'numeric', minute: '2-digit' });

    function tick() {
      var now = new Date();
      clock.textContent = day.format(now) + '\u2002' + time.format(now);
      render();
    }
    tick();
    setInterval(tick, 1000);
  }
})();
