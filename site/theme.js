// AuthBar site: the themes. Loaded before the page is drawn, so a saved theme never flashes in late.
(function () {
  'use strict';

  var THEMES = ['light', 'dark', 'oled', 'matrix', 'phosphor', 'synthwave'];
  var root = document.documentElement;
  var darkMode = window.matchMedia('(prefers-color-scheme: dark)');
  var choice = 'system';

  root.classList.add('js'); // shows the parts of the page that need a script

  // Kept in this browser only, so the theme survives a reload and a change of language.
  function savedTheme() {
    try { return localStorage.getItem('theme'); } catch (e) { return null; }
  }

  function saveTheme(theme) {
    try {
      if (theme === 'system') localStorage.removeItem('theme'); else localStorage.setItem('theme', theme);
    } catch (e) { /* Storage is blocked: the theme lasts until the page closes. */ }
  }

  // System is light or dark, whichever the visitor's device is, like System in the app.
  function applyTheme(theme) {
    choice = THEMES.indexOf(theme) === -1 ? 'system' : theme;
    var shown = choice === 'system' ? (darkMode.matches ? 'dark' : 'light') : choice;
    root.setAttribute('data-theme', shown);
    if (document.body) updatePage(shown);
  }

  function updatePage(shown) {
    document.querySelectorAll('[data-set-theme]').forEach(function (button) {
      button.setAttribute('aria-pressed', String(button.getAttribute('data-set-theme') === choice));
    });
    // The browser's own toolbar takes the page's colour.
    var toolbar = getComputedStyle(root).getPropertyValue('--toolbar').trim();
    document.querySelectorAll('meta[name="theme-color"]').forEach(function (meta) { meta.content = toolbar; });

    var rain = document.querySelector('[data-rain]');
    if (shown === 'matrix' && !rain.firstChild) makeItRain(rain);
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
  darkMode.addEventListener('change', function () { applyTheme(choice); });
  document.addEventListener('DOMContentLoaded', function () {
    applyTheme(choice);
    document.querySelectorAll('[data-set-theme]').forEach(function (button) {
      button.addEventListener('click', function () {
        applyTheme(button.getAttribute('data-set-theme'));
        saveTheme(choice);
      });
    });
  });
  // Going back to a page the browser kept in memory: the theme may have changed since.
  window.addEventListener('pageshow', function (event) {
    if (event.persisted) applyTheme(savedTheme());
  });
})();
