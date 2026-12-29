<p align="center">
  English · <a href="README.de.md">Deutsch</a> · <a href="README.zh-Hans.md">简体中文</a> · <a href="README.tr.md">Türkçe</a> · <a href="README.ja.md">日本語</a>
</p>

<p align="center">
  <img src="docs/images/cover.png" alt="AuthBar: two-factor codes, one click away, in your Mac's menu bar" width="100%">
</p>

<h1 align="center">AuthBar</h1>

<p align="center">
  Two-factor (TOTP) codes in your Mac's menu bar. Unlock with Touch ID, click to copy.<br>
  Offline by design: no account, no cloud, no network access.
</p>

<p align="center">
  <a href="https://apps.apple.com/app/authbar/id6840666276?mt=12"><img src="https://img.shields.io/badge/Mac_App_Store-0A84FF?style=for-the-badge&logo=appstore&logoColor=white" alt="Get AuthBar on the Mac App Store"></a>
  <a href="https://github.com/tberk/authbar/releases/latest"><img src="https://img.shields.io/badge/Download_.dmg-3A3A3C?style=for-the-badge&logo=apple&logoColor=white" alt="Download .dmg"></a>
</p>

<p align="center">
  <a href="https://github.com/tberk/authbar/releases/latest"><img src="https://img.shields.io/github/v/release/tberk/authbar?label=release" alt="Latest release"></a>
  <a href="https://github.com/tberk/authbar/actions/workflows/ci.yml"><img src="https://github.com/tberk/authbar/actions/workflows/ci.yml/badge.svg" alt="CI status"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/tberk/authbar" alt="MIT license"></a>
</p>

<p align="center">
  <a href="https://authbar.tberk.com">Website</a> ·
  <a href="docs/SECURITY.md">Security</a> ·
  <a href="docs/PRIVACY.md">Privacy</a> ·
  <a href="CONTRIBUTING.md">Contributing</a>
</p>

## Install

Requires macOS 27 or later.

**Mac App Store:** [get AuthBar](https://apps.apple.com/app/authbar/id6840666276?mt=12).
The App Store installs updates for you. New versions can arrive there a little
later than on GitHub, because Apple reviews each one.

**Download:** get the `.dmg` from the
[latest release](https://github.com/tberk/authbar/releases/latest), drag AuthBar
to Applications and open it. Builds are signed and notarized, and each release
lists SHA-256 checksums.

**Homebrew:**

```sh
brew install --cask tberk/tap/authbar
```

If Homebrew asks you to trust the third-party cask first, run
`brew trust --cask tberk/tap/authbar` and install again. Later releases arrive
with `brew upgrade`.

## Features

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/panel-dark.png">
  <img src="docs/images/panel-light.png" alt="The AuthBar panel: a hovered account showing its code and countdown, a search with the top match selected, and a copied code">
</picture>

- **Menu bar only.** No Dock icon, no main window. Click the icon for a compact panel.
- **Touch ID or your Mac password** to open. Locks after a short timeout and
  right away on sleep, screen lock or user switch.
- **Keep open for 24 hours** when you need codes all day at a Mac you trust.
  Start or extend it from the panel. It's off by default.
- **Hover to reveal, click to copy.** Type to search, press Return to copy the
  first match.
- **Add accounts** from a Google Authenticator export, a setup QR code or a
  setup key.
- **Organize** with pin, rename, delete and drag to reorder.
- **Back up** to an encrypted `.authbar` file, or move accounts to your phone
  with Google Authenticator transfer QR codes.
- **Careful with the clipboard.** Copied codes are hidden from clipboard
  managers, kept off Universal Clipboard and cleared after 30 seconds.
- **Themes:** System, Light, Dark, OLED, Matrix, Amber Terminal and Synthwave.

<details>
<summary>More screenshots</summary>
<br>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/windows-dark.png">
  <img src="docs/images/windows-light.png" alt="Reviewing accounts found in a Google Authenticator export, and the Settings window">
</picture>

<img src="docs/images/oled.png" alt="The OLED theme: accounts outlined in their own colours on pure black, and the lock screen">

<img src="docs/images/matrix.png" alt="The Matrix theme: green monospaced codes over falling digital rain, and the lock screen">

<img src="docs/images/amber.png" alt="The Amber Terminal theme: glowing amber monospaced codes over scanlines, and the lock screen">

<img src="docs/images/synthwave.png" alt="The Synthwave theme: pink-to-cyan gradient codes over a neon grid, and the lock screen">

</details>

## Back up your accounts

> [!IMPORTANT]
> AuthBar doesn't sync. Your secrets live only in this Mac's Keychain, marked
> device-only, so they aren't in iCloud Keychain and aren't restored to another
> Mac from Time Machine or a migration. If you lose or reset this Mac without a
> backup, the accounts are gone.

Make an encrypted `.authbar` backup or move your accounts into Google
Authenticator on your phone, and keep your services' recovery codes somewhere
safe. [docs/SECURITY.md](docs/SECURITY.md) describes the full security model.

## Contributing

[CONTRIBUTING.md](CONTRIBUTING.md) covers building from source, running the
tests and the project layout. To report a vulnerability, follow
[docs/SECURITY.md](docs/SECURITY.md#reporting-a-vulnerability) and don't open a
public issue.

## License

[MIT](LICENSE)
