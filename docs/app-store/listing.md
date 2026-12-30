# App Store listing

Text to paste into App Store Connect for
<https://apps.apple.com/app/authbar/id6840666276?mt=12>. Apple's character limits
are in parentheses.

Change the translations together with this file: [German](listing.de.md),
[Turkish](listing.tr.md), [Japanese](listing.ja.md) and
[Simplified Chinese](listing.zh-Hans.md).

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
| Marketing URL (optional) | https://authbar.tberk.com |

## App Privacy

Choose **"No, we do not collect data from this app."** Keep this answer, the
[privacy policy](../PRIVACY.md) and `AuthBar/Resources/PrivacyInfo.xcprivacy` in
step.

## Pricing

Free (price tier 0), in all regions, with no In-App Purchases or subscriptions.

## Promotional text (170)

Your two-factor codes, one click away in the menu bar. Touch ID to open, secrets
in this Mac's Keychain, no network access, no accounts, no tracking.

## Keywords (100, comma-separated, no spaces after commas)

```
authenticator,2fa,totp,two-factor,mfa,otp,one-time password,security,touch id,keychain,menu bar
```

## Description (4000)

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
Follow the system appearance, or pick a theme: Light, Dark, OLED with colour outlines on pure black, Matrix with green codes and falling digital rain, Phosphor with a glowing amber screen, or Synthwave with neon codes over a glowing grid.

LANGUAGES
English, German, Simplified Chinese, Turkish and Japanese.

AuthBar lives only in the menu bar: no Dock icon, no main window. It can start at login so your codes are always one click away.

AuthBar is open source: github.com/tberk/authbar
```

## What's New in 1.5.0 (4000)

The first App Store update since 1.0. Replace the description with the one above:
1.0 went live with the review notes pasted in its place. Upload all five
screenshots again.

```
The first update since 1.0, with a new look, new themes and a way to keep AuthBar open all day.

Keep open for 24 hours
• Working at a Mac you trust? Keep AuthBar unlocked for 24 hours. Start it from the bottom of the panel or in Settings › General. It's off by default.
• The panel shows how much time is left. Extend by another 24 hours when a day or less remains.
• Lock Now, switching users and quitting AuthBar always end it.

New design
• Accounts now show as tiles, so more of them fit in the panel. Prefer the list? Switch back in Settings › General.
• Three new themes: OLED with colour outlines on pure black, Phosphor with a glowing amber screen, and Synthwave with neon codes over a glowing grid. Matrix has deeper digital rain and glowing codes.
• Light and Dark are easier to read, with more contrast.
• Choose an accent colour, and a menu bar icon with its own colours.
• Settings is split into clear panes and opens from the gear in the panel.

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

Upload the images in `docs/app-store/screenshots/` in order. See
[Screenshots](../../CONTRIBUTING.md#screenshots) to render them, also in other
languages.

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
- Right-click a tile to pin, rename or delete it. Drag tiles to reorder. Settings > General switches between tiles, a list and a compact list.
- + > Scan Setup QR Code uses the Mac camera to read an otpauth:// QR code from any website's two-factor setup page. + > Import from Google Authenticator reads the transfer QR codes from Google Authenticator's Transfer accounts > Export screen.
- Click the gear for Settings. Backup > Export accounts saves an encrypted .authbar backup (asks for Touch ID and a passphrase) or shows transfer QR codes for a phone. + > Restore AuthBar Backup opens that file again.
- Settings has four panes. General: launch at login, account layout, lock timeout, and Keep open for 24 hours (asks for Touch ID or the password, unless AuthBar was unlocked in the last 3 minutes). The bottom of the panel starts it too, shows the time left and can extend it, up to 48 hours. Appearance: theme (System, Light, Dark, OLED, Matrix, Phosphor, Synthwave), accent colour, and the menu bar icon and its colours. Backup: export and import. About: version, links and Quit.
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
