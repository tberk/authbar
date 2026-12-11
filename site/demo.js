// AuthBar site: the copy button and the demo panel.
// The demo's accounts and codes are made up; nothing here is a real secret.
(function () {
  'use strict';

  var FLASH_MS = 1600;
  var RING_LENGTH = 62.83; // circumference of the r=10 countdown ring

  // Copy button for the Homebrew command
  var copyButton = document.querySelector('[data-copy-target]');
  if (copyButton) {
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
  var demo = document.querySelector('[data-demo]');
  if (!demo) return;

  var search = demo.querySelector('[data-demo-search]');
  var empty = demo.querySelector('[data-demo-empty]');
  var status = demo.querySelector('[data-demo-status]');
  var tiles = Array.prototype.slice.call(demo.querySelectorAll('.account'));

  // The page carries the text, in its own language.
  var copiedText = demo.getAttribute('data-copied');
  var copiedStatus = demo.getAttribute('data-copied-status');

  var state = { active: tiles[0].getAttribute('data-id'), copied: null, query: '' };
  var flashTimer;

  // A stable fake 6-digit code per account and 30 second window.
  function codeFor(id, win) {
    var h = 5381, s = id + ':' + win;
    for (var i = 0; i < s.length; i++) h = ((h * 33) ^ s.charCodeAt(i)) >>> 0;
    var d = String(h % 1000000);
    while (d.length < 6) d = '0' + d;
    return d.slice(0, 3) + ' ' + d.slice(3);
  }

  function matches(tile) {
    return !state.query || tile.getAttribute('data-search').indexOf(state.query) !== -1;
  }

  function render() {
    var now = Date.now();
    var win = Math.floor(now / 30000);
    var left = 30 - (Math.floor(now / 1000) % 30);
    var dash = ((left / 30) * RING_LENGTH).toFixed(1) + ' ' + RING_LENGTH;
    var visible = tiles.filter(matches);
    var active = state.query ? (visible[0] ? visible[0].getAttribute('data-id') : null) : state.active;

    tiles.forEach(function (tile) {
      var id = tile.getAttribute('data-id');
      tile.hidden = visible.indexOf(tile) === -1;
      tile.classList.toggle('is-active', id === active);
      tile.classList.toggle('is-copied', state.copied === id);
      tile.querySelector('[data-code]').textContent = state.copied === id ? copiedText : codeFor(id, win);
      tile.querySelector('[data-secs]').textContent = left;
      tile.querySelector('[data-ring]').setAttribute('stroke-dasharray', dash);
    });
    empty.hidden = visible.length > 0;
  }

  function copy(tile) {
    var id = tile.getAttribute('data-id');
    clearTimeout(flashTimer);
    state.active = id;
    state.copied = id;
    status.textContent = copiedStatus.replace('{name}', tile.querySelector('.name').textContent);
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
      state.active = tile.getAttribute('data-id');
      render();
    };
    tile.addEventListener('mouseenter', select);
    tile.addEventListener('focus', select);
    tile.addEventListener('click', function () { copy(tile); });
  });

  search.addEventListener('input', function () {
    state.query = search.value.trim().toLowerCase();
    render();
  });
  search.addEventListener('keydown', function (e) {
    if (e.key !== 'Enter') return;
    var first = tiles.filter(matches)[0];
    if (first) copy(first);
  });

  render();
  setInterval(render, 1000);
})();
