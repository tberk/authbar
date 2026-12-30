// AuthBar site: the copy button and the demo panel. The themes are in theme.js.
// The demo's accounts and codes are made up; nothing here is a real secret.
(function () {
  'use strict';

  var FLASH_MS = 1600;
  var RING_LENGTH = 62.83; // circumference of the r=10 countdown ring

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

    // While searching, the first match is the active tile, which Return copies. The pointer or the
    // keyboard can preview another match's code beside it, as in the app.
    var state = { active: tiles[0], preview: null, copied: null, query: '' };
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
        tile.classList.toggle('is-preview', Boolean(state.query) && tile === state.preview && tile !== active && tile !== state.copied);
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
        if (state.query) state.preview = tile; else state.active = tile;
        render();
      };
      var deselect = function () {
        if (state.preview !== tile) return;
        state.preview = null;
        render();
      };
      tile.addEventListener('mouseenter', select);
      tile.addEventListener('focus', select);
      tile.addEventListener('mouseleave', deselect);
      tile.addEventListener('blur', deselect);
      tile.addEventListener('click', function () { copy(tile); });
    });

    search.addEventListener('input', function () {
      var query = search.value.trim().toLowerCase();
      // Hold the panel's height while fewer tiles are showing.
      if (query && !state.query) list.style.minHeight = list.getBoundingClientRect().height + 'px';
      if (!query) list.style.minHeight = '';
      state.query = query;
      state.preview = null;
      render();
      // Tell screen readers how many accounts match.
      var result = !query ? '' : empty.hidden ? sections[0].textContent : empty.textContent;
      if (status.textContent !== result) status.textContent = result;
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
    var day = new Intl.DateTimeFormat(document.documentElement.lang, { weekday: 'short', day: 'numeric', month: 'short' });
    var time = new Intl.DateTimeFormat(document.documentElement.lang, { hour: 'numeric', minute: '2-digit' });

    function tick() {
      var now = new Date();
      clock.textContent = day.format(now) + '\u2002' + time.format(now);
      render();
    }
    tick();
    setInterval(tick, 1000);
  }

  setUpCopyButton();
  setUpDemo();
})();
