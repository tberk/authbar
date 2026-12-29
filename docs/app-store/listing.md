# App Store listing

Live at <https://apps.apple.com/app/authbar/id6840666276?mt=12>.

Text to paste into App Store Connect for the macOS app. Character limits are
Apple's and are noted in parentheses.

Translations, on the App Store from 1.4.0: [German](listing.de.md),
[Turkish](listing.tr.md), [Japanese](listing.ja.md) and
[Simplified Chinese](listing.zh-Hans.md). Change them together with this file.

## App information

| Field | Value |
| --- | --- |
| Name (30) | AuthBar |
| Subtitle (30) | 2FA codes in your menu bar |
| Bundle ID | `dev.tberk.AuthBar` |
| SKU | `authbar` |
| Primary category | Utilities |
| Secondary category | Productivity |
| Content rights | Doesn't contain, show or access third-party content |
| Age rating | Answer "None" / "No" to every question (4+) |
| Copyright | 2026 Tugberk Kilic |

## URLs

| Field | Value |
| --- | --- |
| Privacy Policy URL | https://github.com/tberk/authbar/blob/main/docs/PRIVACY.md |
| Support URL | https://github.com/tberk/authbar/issues |
| Marketing URL (optional) | https://github.com/tberk/authbar |

## App Privacy

Choose **"No, we do not collect data from this app."** The result is
"Data Not Collected". This matches `AuthBar/Resources/PrivacyInfo.xcprivacy`.

## Pricing

Free (price tier 0), in all regions. AuthBar is open source, so there are no
In-App Purchases or subscriptions, and no Paid Apps agreement is needed.

## Version 1.0

### Promotional text (170)

Your two-factor codes, one click away in the menu bar. Touch ID to open, secrets
in this Mac's Keychain, no network access, no accounts, no tracking.

### Keywords (100, comma-separated, no spaces after commas)

```
authenticator,2fa,totp,two-factor,mfa,otp,one-time password,security,touch id,keychain,menu bar
```

### Description (4000)

Kept current: this is the text for the next version, not only for 1.0. Don't mix
it up with the review notes at the end of this file, which are for Apple only.

```
AuthBar keeps your two-factor codes in the Mac menu bar. Click the icon, unlock with Touch ID, and copy a code with one click. No phone to find, no window to dig out.

ONE CLICK TO COPY
• Hover an account to see its current code and the 30-second countdown.
• Click to copy. Or start typing to search and press Return to copy the top match.
• Pin the accounts you use most, rename them, and drag to reorder.

BRING YOUR ACCOUNTS
• Import accounts from Google Authenticator exports. Scan the export QR codes, review what was found, then add them.
• Scan a setup QR code with your Mac's camera, or type in a setup key.
• Supports SHA-1, SHA-256 and SHA-512, 6 or 8 digits, and custom periods.

PRIVATE BY DESIGN
• Touch ID or your Mac password to open. AuthBar locks again after a timeout you choose (30 seconds to 5 minutes), and right away when your Mac sleeps, the screen locks or you switch users.
• Need codes all day at a Mac you trust? Keep AuthBar open for 24 hours, and extend it when you need longer. Off by default.
• Secrets are stored only in this Mac's Keychain, marked device-only, so they never sync to iCloud.
• No network access at all. No accounts, no analytics, no tracking.
• Copied codes are hidden from clipboard managers, kept off Universal Clipboard, and cleared after 30 seconds.
• Codes are protected from screenshots and screen sharing where macOS supports it.

BACKUPS YOU CONTROL
Because nothing syncs, AuthBar makes backups easy:
• Save an encrypted backup file (AES-256 with your passphrase) and restore it on this Mac or a new one.
• Or move accounts to your phone with Google Authenticator transfer QR codes.
Every export asks for Touch ID again.

MAKE IT YOURS
Follow the system appearance, or pick a theme: Light, Dark, OLED with colour outlines on pure black, Matrix with green codes and falling digital rain, Amber Terminal with a glowing phosphor screen, or Synthwave with neon codes over a glowing grid.

LANGUAGES
English, German, Simplified Chinese, Turkish and Japanese.

AuthBar lives only in the menu bar: no Dock icon, no main window. It can start at login so your codes are always one click away.

AuthBar is open source: github.com/tberk/authbar
```

### What's New

```
First release.
```

## Version 1.0.1

Promotional text, keywords and description are unchanged from 1.0.

### What's New (4000)

```
Fixes windows that could open behind other apps:
• Importing accounts from another authenticator app: the scanner window now always opens in front, including right after you allow camera access. Before, the camera could turn on while the window stayed hidden behind another app.
• Export: after Touch ID, the Export window comes back to the front, so transfer QR codes and the save panel are no longer hidden.
• Unlocking from the menu bar icon now lets you start typing in search right away.
```

## Version 1.1.0

Promotional text, keywords and description are unchanged from 1.0.

### What's New (4000)

```
A new look, and more ways to make AuthBar yours.

New design
• The menu bar panel and the Add Account, Export and Settings windows are redesigned in all three themes: Light, Dark and Matrix.
• The selected account is highlighted in your accent colour, and each account gets its own colour tile so it's easier to spot.
• The Light theme now applies to the panel even when your menu bar is dark.

New in Settings › Appearance
• Accent colour: pick one of six colours, or match your macOS accent. Matrix keeps its green.
• Account list: choose comfortable or compact rows.
• Menu bar icon: choose from five icons.
```

## Version 1.1.1

Promotional text, keywords and description are unchanged from 1.0.

### What's New (4000)

```
Security and reliability fixes:
• Auto-lock now also runs while the Settings window is open. Before, leaving Settings open kept AuthBar unlocked.
• If your Mac locks or goes to sleep while AuthBar is asking for Touch ID, AuthBar now stays locked.
• Importing accounts: if saving fails part-way, trying again now saves the remaining accounts correctly. Before, a second try could add accounts that showed wrong codes.
• Importing from Google Authenticator: a damaged or invalid transfer QR code can no longer make AuthBar stop responding.
```

## Version 1.2.0

Promotional text, keywords and description are unchanged from 1.0.

### What's New (4000)

```
Keep AuthBar open for 24 hours

• New in Settings › Security: keep AuthBar unlocked for 24 hours, for a long session at a Mac you trust.
• AuthBar asks you to confirm with Touch ID or your password first, then shows a countdown with a Lock Now button.
• While it runs, auto-lock is paused, and sleep, screen lock and the screensaver no longer lock AuthBar.
• Switching users, Lock Now and quitting AuthBar still lock it and end the 24 hours.
```

## Version 1.3.0

Promotional text and keywords are unchanged from 1.0. The description's "MAKE IT
YOURS" paragraph now names the two new themes, a new "LANGUAGES" paragraph lists
the languages, and screenshot 5 shows the new themes.

### What's New (4000)

```
Two new themes, tiles for your accounts, and four new languages

New themes in Settings › Appearance
• Amber Terminal: glowing amber codes on a phosphor screen with scanlines, and a countdown made of blocks.
• Synthwave: pink-to-cyan neon codes over a glowing grid and a starry sky.
• Like Matrix, both are always dark and keep their own colours, so the accent colour doesn't apply to them. Their animated backgrounds pause when Reduce Motion is on.
• Matrix is refined: deeper digital rain, glowing codes and a darker background.

Tiles
• Accounts now show as tiles, so more of them fit in the panel. Hover a tile to see its code, click to copy.
• Prefer the list? Switch back in Settings › General › Layout.

Menu bar icon
• Three new icons in the style of the Matrix, Amber Terminal and Synthwave themes, for any theme.
• Colour icon, in Settings › General, paints the icon in your theme's colours. It's off by default, and Increase Contrast keeps the icon monochrome.

Languages
• AuthBar is now available in German, Simplified Chinese, Turkish and Japanese, and follows the language of your Mac.

Settings
• Settings is now split into General, Appearance, Security, Backup and About panes, and reopens the last one you used.
• About shows the version, links to the website and source code, and how your secrets are kept.

Fixes
• Pinning and unpinning an account no longer moves other accounts. An unpinned account returns to where it was before it was pinned.
```

## Version 1.4.0

The first App Store update since 1.0, so What's New covers every release in
between. Promotional text and keywords are unchanged. Replace the description
with the one above: 1.0 went live with the review notes pasted in its place.
Upload all five screenshots again.

### What's New (4000)

```
The first update since 1.0, with a new look, new themes and a way to keep AuthBar open all day.

Keep open for 24 hours
• Working at a Mac you trust? Keep AuthBar unlocked for 24 hours. Start it from the bottom of the panel or in Settings › Security. It's off by default.
• The panel shows how much time is left. Extend by another 24 hours when a day or less remains.
• Lock Now, switching users and quitting AuthBar always end it.

New design
• Accounts now show as tiles, so more of them fit in the panel. Prefer the list? Switch back in Settings › General.
• Two new themes: Amber Terminal and Synthwave. Matrix has deeper digital rain and glowing codes.
• Choose an accent colour and a menu bar icon.
• Settings is split into clear panes.

Languages
• Now in German, Simplified Chinese, Turkish and Japanese.

Security and reliability
• Codes and transfer QR codes have extra protection against screen capture.
• Auto-lock keeps running while Settings is open.
• AuthBar stays locked if your Mac locks or sleeps during a Touch ID prompt.
• Imports recover safely if saving is interrupted, and damaged QR codes are rejected.
• AuthBar warns you before exporting an incomplete account list.
• The scanner and Export windows no longer open behind other apps.
```

## Screenshots

Upload `docs/app-store/screenshots/01-…05-*.png` in order (2880×1800, accepted
for Mac). They are rendered by `swift scripts/make-readme-images.swift` from the
demo captures made by `scripts/screenshots.sh`.

For another language, pass it to both scripts. The images land in
`build.noindex/app-store/<language>/` and aren't committed:

```bash
scripts/screenshots.sh de && swift scripts/make-readme-images.swift de
```

## App Review information

**Sign-in required:** No.

**Notes** (keep it under 4000 characters):

```
AuthBar has no user accounts, no login, no user-generated content shared with others, and no paid content or In-App Purchases. It is free and open source: github.com/tberk/authbar

PURPOSE AND AUDIENCE
AuthBar is a two-factor authenticator (TOTP, RFC 6238) for the Mac menu bar. It is for anyone who signs in to websites with two-factor codes on their Mac, such as developers, IT staff and everyday users. AuthBar shows the codes in the menu bar behind Touch ID, so a code is one click away and copied to the clipboard. Secrets stay in this Mac's Keychain, device-only, and the app never connects to the network.

HOW TO USE IT (no login, no demo account needed)
- AuthBar is a menu bar app (LSUIElement): there is no Dock icon or main window. After launching, click the shield icon in the menu bar.
- Click Unlock and use Touch ID or the Mac password.
- Click + > Enter Setup Key. Enter any Issuer (e.g. Example) and Account name (e.g. reviewer@example.com), Secret key JBSWY3DPEHPK3PXP, then click Add Account.
- Hover the account's tile to see the 6-digit code and the 30 s countdown. Click it to copy. Type in the search field and press Return to copy the top match.
- Right-click a tile to pin, rename or delete it. Drag tiles to reorder. Settings > General > Layout switches between tiles and a list.
- + > Scan Setup QR Code uses the Mac camera to read an otpauth:// QR code from any website's two-factor setup page. + > Import from Google Authenticator reads the transfer QR codes from Google Authenticator's Transfer accounts > Export screen.
- ... (More) > Export Accounts saves an encrypted .authbar backup (asks for Touch ID and a passphrase) or shows transfer QR codes for a phone. + > Restore AuthBar Backup opens that file again.
- ... > Settings has five panes. General: launch at login, account layout and the menu bar icon. Appearance: theme (System, Light, Dark, OLED, Matrix, Amber Terminal, Synthwave) and accent colour. Security: lock timeout, and Keep open for 24 hours (asks for Touch ID or the password, unless AuthBar was unlocked in the last 3 minutes). The bottom of the panel starts it too, shows the time left and can extend it, up to 48 hours. Backup: export and import. About: version and links.
- The app also locks when the Mac sleeps or the screen locks, except while Keep open for 24 hours is running.
No sample files are needed; the setup key above is enough to try every feature.

EXTERNAL SERVICES
None. AuthBar uses no external services, servers, SDKs, analytics, authentication, payment or AI services. It has no network entitlement. It uses only Apple system frameworks on the device: Keychain and LocalAuthentication (Touch ID), AVFoundation and Vision (reading QR codes in memory), CryptoKit (backup encryption) and ServiceManagement (launch at login).

REGIONAL DIFFERENCES
None. The app works the same in all regions. The interface is in English, German, Simplified Chinese, Turkish and Japanese, and follows the language set for the Mac. To review another language, choose it for AuthBar in System Settings > General > Language & Region > Applications.

REGULATED INDUSTRY / THIRD-PARTY MATERIAL
Not applicable. AuthBar is not in a regulated industry and contains no third-party content. It implements the open TOTP/HOTP standards (RFC 6238/4226) and the publicly documented otpauth:// URI format. It is not affiliated with Google; "Google Authenticator" is named only to describe import and export compatibility.

PERMISSIONS
Camera: used only while scanning a QR code. Frames are processed in memory and never saved or sent.
User-selected files: used only for backup files the user picks in an Open or Save panel.
The app collects no data.

SCREEN CAPTURE
AuthBar asks macOS to exclude its panel and windows from screen capture (NSWindow.sharingType = .none) and draws codes on a capture-protected layer. Screenshots or recordings taken during review may show the app or its codes as blank. This is intended.
```
